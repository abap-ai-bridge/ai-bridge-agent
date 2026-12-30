CLASS ltd_transport DEFINITION FOR TESTING.
  PUBLIC SECTION.
    INTERFACES zif_aib_llm_transport.
    DATA http_status TYPE i VALUE 200.
    DATA body TYPE string.
    DATA request TYPE zif_aib_llm_transport=>ty_request.
ENDCLASS.
CLASS ltd_transport IMPLEMENTATION.
  METHOD zif_aib_llm_transport~post.
    me->request = request.
    result-http_status = http_status.
    TRY.
        result-body = zcl_aib_utf8=>encode( body ).
      CATCH zcx_aib_json.
        cl_abap_unit_assert=>fail( ).
    ENDTRY.
  ENDMETHOD.
ENDCLASS.
CLASS ltcl_openai DEFINITION FOR TESTING RISK LEVEL HARMLESS DURATION SHORT FINAL.
  PRIVATE SECTION.
    DATA transport TYPE REF TO ltd_transport.
    DATA cut TYPE REF TO zif_aib_llm.
    METHODS setup.
    METHODS complete IMPORTING effort TYPE string OPTIONAL
                     RETURNING VALUE(result) TYPE zif_aib_llm=>ty_reply RAISING zcx_aib_llm.
    METHODS builds_request FOR TESTING RAISING cx_static_check.
    METHODS reasoning_travels_along FOR TESTING RAISING cx_static_check.
    METHODS reads_function_call FOR TESTING RAISING cx_static_check.
    METHODS reads_answer FOR TESTING RAISING cx_static_check.
    METHODS refusal FOR TESTING RAISING cx_static_check.
    METHODS incomplete_starts_no_tool FOR TESTING RAISING cx_static_check.
    METHODS content_filter FOR TESTING RAISING cx_static_check.
    METHODS failed FOR TESTING.
    METHODS one_item_per_result FOR TESTING.
ENDCLASS.
CLASS ltcl_openai IMPLEMENTATION.
  METHOD setup.
    transport = NEW #( ).
    transport->body = `{"status":"completed","output":[]}`.
    cut = NEW zcl_aib_llm_openai( transport ).
  ENDMETHOD.
  METHOD complete.
    result = cut->complete( VALUE #(
      model        = VALUE #( model_id = 'some-model' max_output = 500 effort = effort )
      instructions = `Be brief`
      tools        = VALUE #( ( name = `find` description = `Finds` input_schema = `{"type":"object"}` ) )
      conversation = cut->user_message( `Hello` ) ) ).
  ENDMETHOD.
  METHOD builds_request.
    complete( ).
    cl_abap_unit_assert=>assert_equals(
      act = transport->request-body
      exp = `{"model":"some-model","max_output_tokens":500,"store":false,"instructions":"Be brief",` &&
            `"tools":[{"type":"function","name":"find","description":"Finds","parameters":{"type":"object"},"strict":false}],` &&
            `"input":[{"role":"user","content":"Hello"}]}` ).
    cl_abap_unit_assert=>assert_equals( act = transport->request-key_header-value exp = `Bearer ` ).
  ENDMETHOD.
  METHOD reasoning_travels_along.
    complete( `low` ).
    cl_abap_unit_assert=>assert_differs( act = find( val = transport->request-body
      sub = `"reasoning":{"effort":"low"},"include":["reasoning.encrypted_content"]` ) exp = -1 ).
  ENDMETHOD.
  METHOD reads_function_call.
    DATA(reasoning) = `{"type":"reasoning","id":"rs_1","summary":[],"encrypted_content":"abc="}`.
    DATA(function_call) = `{"type":"function_call","id":"fc_1","call_id":"c1","name":"find","arguments":"{\"id\":17}"}`.
    transport->body = `{"status":"completed","output":[` && reasoning && `,` && function_call &&
                      `],"usage":{"input_tokens":5,"output_tokens":7}}`.
    DATA(reply) = complete( ).
    cl_abap_unit_assert=>assert_equals( act = reply-outcome exp = zif_aib_llm=>outcome-tools ).
    cl_abap_unit_assert=>assert_equals( act = reply-tool_calls exp = VALUE zif_aib_llm=>tt_tool_call(
      ( id = `c1` name = `find` args_json = `{"id":17}` ) ) ).
    cl_abap_unit_assert=>assert_equals( act = reply-items exp = VALUE zif_aib_llm=>tt_item(
      ( reasoning ) ( function_call ) ) ).
    cl_abap_unit_assert=>assert_equals( act = reply-input_tokens exp = 5 ).
  ENDMETHOD.
  METHOD reads_answer.
    transport->body = `{"status":"completed","output":[{"type":"message","content":[{"type":"output_text","text":"Hi"}]}]}`.
    DATA(reply) = complete( ).
    cl_abap_unit_assert=>assert_equals( act = reply-outcome exp = zif_aib_llm=>outcome-answer ).
    cl_abap_unit_assert=>assert_equals( act = reply-text exp = `Hi` ).
  ENDMETHOD.
  METHOD refusal.
    transport->body = `{"status":"completed","output":[{"type":"message","content":[{"type":"refusal","refusal":"No"}]}]}`.
    cl_abap_unit_assert=>assert_equals( act = complete( )-outcome exp = zif_aib_llm=>outcome-refused ).
  ENDMETHOD.
  METHOD incomplete_starts_no_tool.
    transport->body = `{"status":"incomplete","incomplete_details":{"reason":"max_output_tokens"},` &&
      `"output":[{"type":"function_call","call_id":"c1","name":"find","arguments":"{"}]}`.
    DATA(reply) = complete( ).
    cl_abap_unit_assert=>assert_equals( act = reply-outcome exp = zif_aib_llm=>outcome-cut_off ).
    cl_abap_unit_assert=>assert_initial( reply-tool_calls ).
  ENDMETHOD.
  METHOD content_filter.
    transport->body = `{"status":"incomplete","incomplete_details":{"reason":"content_filter"},"output":[]}`.
    cl_abap_unit_assert=>assert_equals( act = complete( )-outcome exp = zif_aib_llm=>outcome-refused ).
  ENDMETHOD.
  METHOD failed.
    transport->body = `{"status":"failed","output":[]}`.
    TRY.
        complete( ).
        cl_abap_unit_assert=>fail( ).
      CATCH zcx_aib_llm INTO DATA(error).
        cl_abap_unit_assert=>assert_equals( act = error->error_type exp = `status failed` ).
    ENDTRY.
  ENDMETHOD.
  METHOD one_item_per_result.
    cl_abap_unit_assert=>assert_equals(
      act = cut->tool_results( VALUE #( ( id = `a` text = `1` ) ( id = `b` text = `No` is_error = abap_true ) ) )
      exp = VALUE zif_aib_llm=>tt_item(
        ( `{"type":"function_call_output","call_id":"a","output":"1"}` )
        ( `{"type":"function_call_output","call_id":"b","output":"Error: No"}` ) ) ).
  ENDMETHOD.
ENDCLASS.
