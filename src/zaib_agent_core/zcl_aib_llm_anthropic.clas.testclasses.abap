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
CLASS ltcl_anthropic DEFINITION FOR TESTING RISK LEVEL HARMLESS DURATION SHORT FINAL.
  PRIVATE SECTION.
    DATA transport TYPE REF TO ltd_transport.
    DATA cut TYPE REF TO zif_aib_llm.
    METHODS setup.
    METHODS complete RETURNING VALUE(result) TYPE zif_aib_llm=>ty_reply RAISING zcx_aib_llm.
    METHODS builds_request FOR TESTING RAISING cx_static_check.
    METHODS reads_tool_use FOR TESTING RAISING cx_static_check.
    METHODS reads_answer FOR TESTING RAISING cx_static_check.
    METHODS cut_off_starts_no_tool FOR TESTING RAISING cx_static_check.
    METHODS refusal FOR TESTING RAISING cx_static_check.
    METHODS unknown_stop_reason FOR TESTING.
    METHODS provider_error FOR TESTING.
    METHODS wrong_key_is_not_repeated FOR TESTING.
    METHODS html_error_page FOR TESTING.
    METHODS all_results_in_one_message FOR TESTING.
ENDCLASS.
CLASS ltcl_anthropic IMPLEMENTATION.
  METHOD setup.
    transport = NEW #( ).
    cut = NEW zcl_aib_llm_anthropic( transport ).
  ENDMETHOD.
  METHOD complete.
    result = cut->complete( VALUE #(
      model        = VALUE #( model_id = 'claude-opus-5-6' effort = 'medium' )
      instructions = `Be "brief"`
      tools        = VALUE #( ( name = `find` description = `Finds` input_schema = `{"type":"object"}` ) )
      conversation = cut->user_message( `Hello` ) ) ).
  ENDMETHOD.
  METHOD builds_request.
    transport->body = `{"content":[],"stop_reason":"end_turn"}`.
    complete( ).
    cl_abap_unit_assert=>assert_equals(
      act = transport->request-body
      exp = `{"model":"claude-opus-5-6","max_tokens":16000,"cache_control":{"type":"ephemeral"},` &&
            `"output_config":{"effort":"medium"},"system":"Be \"brief\"",` &&
            `"tools":[{"name":"find","description":"Finds","input_schema":{"type":"object"}}],` &&
            `"messages":[{"role":"user","content":"Hello"}]}` ).
    cl_abap_unit_assert=>assert_equals( act = transport->request-key_header-name exp = `x-api-key` ).
    cl_abap_unit_assert=>assert_equals( act = transport->request-path exp = `/v1/messages` ).
  ENDMETHOD.
  METHOD reads_tool_use.
    DATA(content) = `[{"type":"thinking","thinking":"","signature":"a/b+c=="},` &&
                    `{"type":"tool_use","id":"t1","name":"find","input":{"id":17,"tags":["x"]}}]`.
    transport->body = `{"content":` && content && `,"stop_reason":"tool_use",` &&
      `"usage":{"input_tokens":5,"cache_creation_input_tokens":null,"cache_read_input_tokens":100,"output_tokens":7}}`.
    DATA(reply) = complete( ).
    cl_abap_unit_assert=>assert_equals( act = reply-outcome exp = zif_aib_llm=>outcome-tools ).
    cl_abap_unit_assert=>assert_equals( act = reply-tool_calls exp = VALUE zif_aib_llm=>tt_tool_call(
      ( id = `t1` name = `find` args_json = `{"id":17,"tags":["x"]}` ) ) ).
    " Unchanged, including the signature of the reasoning
    cl_abap_unit_assert=>assert_equals( act = reply-items exp = VALUE zif_aib_llm=>tt_item(
      ( `{"role":"assistant","content":` && content && `}` ) ) ).
    cl_abap_unit_assert=>assert_equals( act = reply-input_tokens exp = 105 ).
    cl_abap_unit_assert=>assert_equals( act = reply-output_tokens exp = 7 ).
  ENDMETHOD.
  METHOD reads_answer.
    transport->body = `{"content":[{"type":"text","text":"Order "},{"type":"text","text":"201"}],"stop_reason":"end_turn"}`.
    DATA(reply) = complete( ).
    cl_abap_unit_assert=>assert_equals( act = reply-outcome exp = zif_aib_llm=>outcome-answer ).
    cl_abap_unit_assert=>assert_equals( act = reply-text exp = `Order 201` ).
  ENDMETHOD.
  METHOD cut_off_starts_no_tool.
    transport->body = `{"content":[{"type":"tool_use","id":"t1","name":"find","input":{}}],"stop_reason":"max_tokens"}`.
    DATA(reply) = complete( ).
    cl_abap_unit_assert=>assert_equals( act = reply-outcome exp = zif_aib_llm=>outcome-cut_off ).
    cl_abap_unit_assert=>assert_initial( reply-tool_calls ).
  ENDMETHOD.
  METHOD refusal.
    transport->body = `{"content":[],"stop_reason":"refusal"}`.
    cl_abap_unit_assert=>assert_equals( act = complete( )-outcome exp = zif_aib_llm=>outcome-refused ).
  ENDMETHOD.
  METHOD unknown_stop_reason.
    transport->body = `{"content":[],"stop_reason":"schema_enforcement_failed"}`.
    TRY.
        complete( ).
        cl_abap_unit_assert=>fail( ).
      CATCH zcx_aib_llm INTO DATA(error).
        cl_abap_unit_assert=>assert_equals( act = error->error_type exp = `stop_reason schema_enforcement_failed` ).
    ENDTRY.
  ENDMETHOD.
  METHOD provider_error.
    transport->http_status = 429.
    transport->body = `{"type":"error","error":{"type":"rate_limit_error","message":"Too fast"}}`.
    TRY.
        complete( ).
        cl_abap_unit_assert=>fail( ).
      CATCH zcx_aib_llm INTO DATA(error).
        cl_abap_unit_assert=>assert_equals( act = error->error_type exp = `rate_limit_error` ).
        cl_abap_unit_assert=>assert_equals( act = error->http_status exp = 429 ).
        cl_abap_unit_assert=>assert_equals( act = error->get_text( ) exp = `HTTP 429 (rate_limit_error): Too fast` ).
    ENDTRY.
  ENDMETHOD.
  METHOD wrong_key_is_not_repeated.
    transport->http_status = 401.
    transport->body = `{"error":{"type":"authentication_error","message":"Wrong key sk-1234"}}`.
    TRY.
        complete( ).
        cl_abap_unit_assert=>fail( ).
      CATCH zcx_aib_llm INTO DATA(error).
        cl_abap_unit_assert=>assert_equals( act = find( val = error->get_text( ) sub = `sk-1234` ) exp = -1 ).
    ENDTRY.
  ENDMETHOD.
  METHOD html_error_page.
    transport->http_status = 502.
    transport->body = `<html>Bad gateway</html>`.
    TRY.
        complete( ).
        cl_abap_unit_assert=>fail( ).
      CATCH zcx_aib_llm INTO DATA(error).
        cl_abap_unit_assert=>assert_equals( act = error->error_type exp = `http_502` ).
    ENDTRY.
  ENDMETHOD.
  METHOD all_results_in_one_message.
    cl_abap_unit_assert=>assert_equals(
      act = cut->tool_results( VALUE #( ( id = `a` text = `{"n":1}` ) ( id = `b` text = `No` is_error = abap_true ) ) )
      exp = VALUE zif_aib_llm=>tt_item( (
        `{"role":"user","content":[{"type":"tool_result","tool_use_id":"a","content":"{\"n\":1}"},` &&
        `{"type":"tool_result","tool_use_id":"b","content":"No","is_error":true}]}` ) ) ).
  ENDMETHOD.
ENDCLASS.
