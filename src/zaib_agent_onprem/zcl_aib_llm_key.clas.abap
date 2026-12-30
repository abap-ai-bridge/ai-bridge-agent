"! API keys, encrypted with the SSF application ZAIB. The key pair is a PSE in STRUST.
"! Whoever may develop in the system can read a key with code. Use one key per system and a spending limit.
CLASS zcl_aib_llm_key DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    CONSTANTS ssf_application TYPE ssfargs-applic VALUE 'ZAIB'.
    "! Replaces the key of the connection. Checks ZAIB_CONN, does not commit.
    METHODS save
      IMPORTING connection TYPE zaib_llm_key-conn_id
                api_key    TYPE string
      RAISING   zcx_aib_llm.
    METHODS read
      IMPORTING connection    TYPE zaib_llm_key-conn_id
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_aib_llm.
  PRIVATE SECTION.
    TYPES:
      BEGIN OF ty_ssf,
        toolkit    TYPE ssfparms-ssftoolkit,
        format     TYPE ssfparms-ssfformat,
        pab        TYPE ssfparms-pab,
        profile_id TYPE ssfargs-profileid,
        profile    TYPE ssfargs-profile,
        algorithm  TYPE ssfargs-encralg,
      END OF ty_ssf.
    METHODS read_parameters
      RETURNING VALUE(result) TYPE ty_ssf
      RAISING   zcx_aib_llm.
    METHODS fail
      IMPORTING message TYPE string
      RAISING   zcx_aib_llm.
ENDCLASS.
CLASS zcl_aib_llm_key IMPLEMENTATION.
  METHOD save.
    DATA recipients TYPE STANDARD TABLE OF ssfinfo.
    DATA encrypted TYPE xstring.
    DATA crc TYPE ssfparms-ssfcrc.
    DATA plain TYPE xstring.
    AUTHORITY-CHECK OBJECT 'ZAIB_CONN'
      ID 'ZAIB_CNAM' FIELD connection
      ID 'ACTVT'     FIELD '02'.
    IF sy-subrc <> 0.
      fail( |You may not change connection { connection }.| ).
    ENDIF.
    IF api_key IS INITIAL.
      fail( `The API key is empty.` ).
    ENDIF.
    TRY.
        plain = zcl_aib_utf8=>encode( api_key ).
      CATCH zcx_aib_json.
        fail( `The API key has invalid characters.` ).
    ENDTRY.
    DATA(ssf) = read_parameters( ).
    recipients = VALUE #( ( id = ssf-profile_id ) ).
    CALL FUNCTION 'SSFW_KRN_ENVELOPE'
      EXPORTING
        ssftoolkit          = ssf-toolkit
        str_format          = ssf-format
        b_inenc             = 'X'
        str_pab             = ssf-pab
        str_sym_encr_alg    = ssf-algorithm
        ostr_input_data     = plain
      IMPORTING
        ostr_enveloped_data = encrypted
        crc                 = crc
      TABLES
        recipient_list      = recipients
      EXCEPTIONS
        OTHERS              = 1.
    IF sy-subrc <> 0 OR crc <> 0 OR encrypted IS INITIAL.
      fail( |The API key could not be encrypted. Check SSF application { ssf_application } in STRUST.| ).
    ENDIF.
    DATA(entry) = VALUE zaib_llm_key( conn_id = connection key_data = encrypted changed_by = sy-uname ).
    GET TIME STAMP FIELD entry-changed_at.
    MODIFY zaib_llm_key FROM @entry.
  ENDMETHOD.

  METHOD read.
    DATA recipients TYPE STANDARD TABLE OF ssfinfo.
    DATA plain TYPE xstring.
    DATA crc TYPE ssfparms-ssfcrc.
    SELECT SINGLE key_data FROM zaib_llm_key WHERE conn_id = @connection INTO @DATA(encrypted).
    IF sy-subrc <> 0.
      fail( |Connection { connection } has no API key. Enter it with report ZAIB_LLM_KEY_SET.| ).
    ENDIF.
    DATA(ssf) = read_parameters( ).
    recipients = VALUE #( ( id = ssf-profile_id profile = ssf-profile ) ).
    CALL FUNCTION 'SSFW_KRN_DEVELOPE'
      EXPORTING
        ssftoolkit          = ssf-toolkit
        str_format          = ssf-format
        b_outdec            = 'X'
        ostr_enveloped_data = encrypted
      IMPORTING
        ostr_output_data    = plain
        crc                 = crc
      TABLES
        recipient           = recipients
      EXCEPTIONS
        OTHERS              = 1.
    IF sy-subrc <> 0 OR crc <> 0 OR plain IS INITIAL.
      fail( |The API key of { connection } cannot be decrypted. Enter it again if the PSE was replaced.| ).
    ENDIF.
    TRY.
        result = cl_abap_conv_codepage=>create_in( )->convert( plain ).
      CATCH cx_sy_conversion_codepage.
        fail( |The API key of { connection } is damaged. Enter it again.| ).
    ENDTRY.
  ENDMETHOD.

  METHOD read_parameters.
    DATA found TYPE ssfargs-applic.
    " SSF_GET_PARAMETER replaces a missing PSE with the one of DFAULT or of the system without an error
    SELECT SINGLE pab, profile FROM ssfargs WHERE applic = @ssf_application INTO @DATA(own).
    IF sy-subrc <> 0 OR own-pab IS INITIAL OR own-profile IS INITIAL
        OR own-pab CS 'SAPSYS' OR own-profile CS 'SAPSYS'.
      fail( |SSF application { ssf_application } has no key pair of its own, see the README.| ).
    ENDIF.
    CALL FUNCTION 'SSF_GET_PARAMETER'
      EXPORTING
        application   = ssf_application
      IMPORTING
        appfound      = found
        ssftoolkit    = result-toolkit
        str_format    = result-format
        str_pab       = result-pab
        str_profileid = result-profile_id
        str_profile   = result-profile
        str_encralg   = result-algorithm
      EXCEPTIONS
        OTHERS        = 1.
    IF sy-subrc <> 0 OR found <> ssf_application.
      fail( |SSF application { ssf_application } is not set up, see the README.| ).
    ENDIF.
    IF result-algorithm NP 'AES*'.
      fail( |SSF application { ssf_application } must encrypt with AES, not { result-algorithm }.| ).
    ENDIF.
  ENDMETHOD.

  METHOD fail.
    RAISE EXCEPTION TYPE zcx_aib_llm EXPORTING message = message error_type = `api_key`.
  ENDMETHOD.
ENDCLASS.
