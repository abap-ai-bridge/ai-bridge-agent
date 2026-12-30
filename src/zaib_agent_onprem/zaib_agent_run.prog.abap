*&---------------------------------------------------------------------*
*& Runs a process with one question and shows the answer
*&---------------------------------------------------------------------*
REPORT zaib_agent_run.

PARAMETERS p_proc TYPE zaib_process-access_id OBLIGATORY DEFAULT 'DEMO_AGENT'.
PARAMETERS p_input TYPE c LENGTH 255 LOWER CASE OBLIGATORY VISIBLE LENGTH 60.

INITIALIZATION.
  %_p_proc_%_app_%-text = 'Process'.
  %_p_input_%_app_%-text = 'Question'.

START-OF-SELECTION.
  DATA(result) = zcl_aib_agent_onprem=>create( )->run( process = CONV #( p_proc )
                                                       input   = CONV #( p_input ) ).
  WRITE / |Status { result-status } { result-message }|.
  WRITE / |Model calls { result-steps }, tokens in { result-input_tokens }, out { result-output_tokens }|.
  WRITE / |Run { result-run_id }|.
  SKIP.
  SPLIT result-text AT cl_abap_char_utilities=>newline INTO TABLE DATA(lines).
  LOOP AT lines INTO DATA(line).
    WHILE strlen( line ) > 120.
      WRITE / substring( val = line len = 120 ).
      line = substring( val = line off = 120 ).
    ENDWHILE.
    WRITE / line.
  ENDLOOP.
