*&---------------------------------------------------------------------*
*& Enters or replaces the API key of a connection. The key is never shown.
*&---------------------------------------------------------------------*
REPORT zaib_llm_key_set.

PARAMETERS p_conn TYPE zaib_llm_key-conn_id OBLIGATORY.
PARAMETERS p_secret TYPE c LENGTH 255 LOWER CASE VISIBLE LENGTH 60.

INITIALIZATION.
  %_p_conn_%_app_%-text = 'Connection'.
  %_p_secret_%_app_%-text = 'API key'.

AT SELECTION-SCREEN OUTPUT.
  LOOP AT SCREEN INTO DATA(field).
    IF field-name = 'P_SECRET'.
      field-invisible = '1'.
      MODIFY SCREEN FROM field.
    ENDIF.
  ENDLOOP.

AT SELECTION-SCREEN.
  " A variant or a background job would store the key as plain text
  IF sy-ucomm = 'SPOS' OR sy-ucomm = 'SJOB' OR sy-ucomm = 'PRIN'.
    CLEAR p_secret.
    MESSAGE 'Variants and background jobs are not possible here' TYPE 'E'.
  ENDIF.

START-OF-SELECTION.
  IF sy-batch = abap_true.
    RETURN.
  ENDIF.
  TRY.
      NEW zcl_aib_llm_key( )->save( connection = p_conn
                                    api_key    = condense( CONV string( p_secret ) ) ).
      COMMIT WORK.
      " Read it back, so that a wrong PSE shows now and not in the first run
      NEW zcl_aib_llm_key( )->read( p_conn ).
      CLEAR p_secret.
      WRITE / |API key of { p_conn } saved and encrypted.|.
    CATCH zcx_aib_llm INTO DATA(error).
      CLEAR p_secret.
      WRITE / error->get_text( ).
  ENDTRY.
