"! What all providers have in common: HTTP status, error object, numbers
CLASS zcl_aib_llm_response DEFINITION PUBLIC FINAL CREATE PRIVATE.
  PUBLIC SECTION.
    CLASS-METHODS parse
      IMPORTING response      TYPE zif_aib_llm_transport=>ty_response
      RETURNING VALUE(result) TYPE REF TO zcl_aib_json
      RAISING   zcx_aib_llm.
    "! 0 if the field is missing or null
    CLASS-METHODS read_number
      IMPORTING json          TYPE REF TO zcl_aib_json
                parent_id     TYPE i
                name          TYPE string
      RETURNING VALUE(result) TYPE i.
    CLASS-METHODS unexpected
      IMPORTING http_status TYPE i
                detail      TYPE string
      RAISING   zcx_aib_llm.
  PRIVATE SECTION.
    CLASS-METHODS raise_error
      IMPORTING http_status TYPE i
                json        TYPE REF TO zcl_aib_json
      RAISING   zcx_aib_llm.
ENDCLASS.
CLASS zcl_aib_llm_response IMPLEMENTATION.
  METHOD parse.
    DATA(is_ok) = xsdbool( response-http_status BETWEEN 200 AND 299 ).
    TRY.
        result = zcl_aib_json=>parse( response-body ).
      CATCH zcx_aib_json INTO DATA(json_error).
        IF is_ok = abap_true.
          RAISE EXCEPTION TYPE zcx_aib_llm
            EXPORTING message     = |The provider sent an unreadable response: { json_error->get_text( ) }|
                      error_type  = `invalid_response`
                      http_status = response-http_status
                      previous    = json_error.
        ENDIF.
    ENDTRY.
    IF is_ok = abap_false.
      raise_error( http_status = response-http_status json = result ).
    ENDIF.
  ENDMETHOD.

  METHOD raise_error.
    DATA error_type TYPE string.
    DATA message TYPE string.
    IF json IS BOUND.
      DATA(error) = json->child( name = `error` ).
      IF error-id <> 0.
        error_type = json->child( parent_id = error-id name = `type` )-value.
        message = json->child( parent_id = error-id name = `message` )-value.
      ENDIF.
    ENDIF.
    IF error_type IS INITIAL.
      error_type = |http_{ http_status }|.
    ENDIF.
    " Some providers repeat parts of a wrong API key in the text
    IF http_status = 401 OR http_status = 403 OR message IS INITIAL.
      message = |The provider rejected the call with HTTP { http_status } ({ error_type }).|.
    ELSE.
      message = |HTTP { http_status } ({ error_type }): { message }|.
    ENDIF.
    RAISE EXCEPTION TYPE zcx_aib_llm
      EXPORTING message = message error_type = error_type http_status = http_status.
  ENDMETHOD.

  METHOD unexpected.
    RAISE EXCEPTION TYPE zcx_aib_llm
      EXPORTING message     = |The model stopped without a usable result: { detail }|
                error_type  = detail
                http_status = http_status.
  ENDMETHOD.

  METHOD read_number.
    DATA(node) = json->child( parent_id = parent_id name = name ).
    IF node-id <> 0 AND node-kind = zcl_aib_json=>node_kind-num.
      TRY.
          result = node-value.
        CATCH cx_sy_conversion_error.
          CLEAR result.
      ENDTRY.
    ENDIF.
  ENDMETHOD.
ENDCLASS.
