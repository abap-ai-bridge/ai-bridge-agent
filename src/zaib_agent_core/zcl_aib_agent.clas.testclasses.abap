"! Everything around the loop. The provider format is real, only its HTTP call is replaced.
CLASS ltd_all DEFINITION FOR TESTING.
  PUBLIC SECTION.
    INTERFACES zif_aib_agent_auth.
    INTERFACES zif_aib_agent_store.
    INTERFACES zif_aib_llm_transport.
    INTERFACES zif_aib_catalog.
    INTERFACES zif_aib_invoker.
    INTERFACES zif_aib_tx.
    DATA allowed TYPE abap_bool VALUE abap_true.
    DATA config TYPE zif_aib_agent_store=>ty_config.
    DATA config_missing TYPE abap_bool.
    DATA tools TYPE zif_aib_invoker=>tt_tool.
    DATA mandatory TYPE zif_aib_catalog=>tt_tool_name.
    DATA outcome TYPE zif_aib_invoker=>ty_outcome.
    DATA context TYPE zif_aib_invoker=>ty_context.
    "! Responses of the provider in this order, the last one repeats
    DATA responses TYPE STANDARD TABLE OF string WITH EMPTY KEY.
    DATA no_connection TYPE abap_bool.
    DATA requests TYPE STANDARD TABLE OF string WITH EMPTY KEY.
    DATA log TYPE STANDARD TABLE OF zaib_llm_run WITH EMPTY KEY.
    DATA trace TYPE string.
    "! The tool returns a placeholder and the model repeats it
    DATA hides_customer TYPE abap_bool.
ENDCLASS.
CLASS ltd_all IMPLEMENTATION.
  METHOD zif_aib_agent_auth~may_run.
    result = xsdbool( allowed = abap_true AND process = 'P1' ).
  ENDMETHOD.
  METHOD zif_aib_agent_store~read_config.
    IF config_missing = abap_true.
      RAISE EXCEPTION TYPE zcx_aib_llm EXPORTING message = `No model`.
    ENDIF.
    result = config.
    result-process-access_id = process.
  ENDMETHOD.
  METHOD zif_aib_agent_store~start_call.
    trace = trace && `A`.
  ENDMETHOD.
  METHOD zif_aib_agent_store~finish_call.
    trace = trace && `E`.
    APPEND entry TO log.
  ENDMETHOD.
  METHOD zif_aib_llm_transport~post.
    trace = trace && `P`.
    APPEND request-body TO requests.
    IF no_connection = abap_true.
      RAISE EXCEPTION TYPE zcx_aib_llm EXPORTING message = `No connection` error_type = `connection`.
    ENDIF.
    result-http_status = 200.
    TRY.
        result-body = zcl_aib_utf8=>encode( responses[ nmin( val1 = lines( requests ) val2 = lines( responses ) ) ] ).
      CATCH zcx_aib_json.
        cl_abap_unit_assert=>fail( ).
    ENDTRY.
  ENDMETHOD.
  METHOD zif_aib_catalog~read_all.
    RETURN.
  ENDMETHOD.
  METHOD zif_aib_catalog~read_one.
    RETURN.
  ENDMETHOD.
  METHOD zif_aib_catalog~read_mandatory.
    result = mandatory.
  ENDMETHOD.
  METHOD zif_aib_catalog~read_instructions.
    RETURN.
  ENDMETHOD.
  METHOD zif_aib_invoker~list.
    me->context = context.
    result = tools.
  ENDMETHOD.
  METHOD zif_aib_invoker~get_instructions.
    result = `Be brief`.
  ENDMETHOD.
  METHOD zif_aib_invoker~call.
    trace = trace && `X`.
    result = outcome.
    IF hides_customer = abap_true.
      TRY.
          DATA(placeholder) = context-vault->hide( type = 'CUSTOMER' value = `17` name = `Miller` ).
        CATCH zcx_aib_tool.
          cl_abap_unit_assert=>fail( ).
      ENDTRY.
      result-json = |\{"customer":"{ placeholder }"\}|.
      APPEND |\{"content":[\{"type":"text","text":"Found { placeholder }"\}],"stop_reason":"end_turn"\}| TO responses.
    ENDIF.
  ENDMETHOD.
  METHOD zif_aib_tx~save_log.
    trace = trace && `S`.
  ENDMETHOD.
  METHOD zif_aib_tx~discard.
    RETURN.
  ENDMETHOD.
ENDCLASS.

CLASS ltcl_agent DEFINITION FOR TESTING RISK LEVEL HARMLESS DURATION SHORT FINAL.
  PRIVATE SECTION.
    CONSTANTS answer TYPE string VALUE `{"content":[{"type":"text","text":"Order 201"}],"stop_reason":"end_turn",` &
      `"usage":{"input_tokens":20,"output_tokens":2}}`.
    CONSTANTS tool_use TYPE string VALUE `{"content":[{"type":"tool_use","id":"t1","name":"find","input":{"id":17}}],` &
      `"stop_reason":"tool_use","usage":{"input_tokens":10,"output_tokens":5}}`.
    DATA double TYPE REF TO ltd_all.
    DATA cut TYPE REF TO zif_aib_agent.
    METHODS setup.
    METHODS run RETURNING VALUE(result) TYPE zif_aib_agent=>ty_result.
    METHODS assert_no_call IMPORTING status TYPE c.
    METHODS answers_with_tool FOR TESTING.
    METHODS conversation_only_grows FOR TESTING.
    METHODS describes_result_fields FOR TESTING.
    METHODS tool_error_goes_to_model FOR TESTING.
    METHODS unavailable_tool FOR TESTING.
    METHODS not_allowed FOR TESTING.
    METHODS too_long_name FOR TESTING.
    METHODS configuration_missing FOR TESTING.
    METHODS no_usable_tool FOR TESTING.
    METHODS mandatory_tool_missing FOR TESTING.
    METHODS step_limit FOR TESTING.
    METHODS token_limit FOR TESTING.
    METHODS refused FOR TESTING.
    METHODS cut_off FOR TESTING.
    METHODS connection_fails FOR TESTING.
    METHODS answer_has_real_values FOR TESTING.
    METHODS known_values_stay_here FOR TESTING.
    METHODS known_values_not_protected FOR TESTING.
    METHODS known_value_with_bad_type FOR TESTING.
ENDCLASS.
CLASS ltcl_agent IMPLEMENTATION.
  METHOD setup.
    double = NEW #( ).
    double->config = VALUE #( model = VALUE #( model_id = 'm' ) connection = VALUE #( conn_id = 'C1' api_format = 'A' ) ).
    double->tools = VALUE #( ( name = `find` input_schema = `{}` ) ).
    double->outcome = VALUE #( status = 'S' json = `{"items":[201]}` ).
    double->responses = VALUE #( ( tool_use ) ( answer ) ).
    cut = NEW zcl_aib_agent( auth        = double
                             store       = double
                             llm_factory = NEW zcl_aib_llm_factory( double )
                             catalog     = double
                             invoker     = double
                             tx          = double ).
  ENDMETHOD.
  METHOD run.
    result = cut->run( process = `p1` input = `Orders of 17?` ).
  ENDMETHOD.
  METHOD assert_no_call.
    DATA(result) = run( ).
    cl_abap_unit_assert=>assert_equals( act = result-status exp = status ).
    cl_abap_unit_assert=>assert_not_initial( result-message ).
    cl_abap_unit_assert=>assert_initial( double->trace ).
  ENDMETHOD.
  METHOD answers_with_tool.
    DATA(result) = run( ).
    cl_abap_unit_assert=>assert_equals( act = result-status exp = 'S' ).
    cl_abap_unit_assert=>assert_equals( act = result-text exp = `Order 201` ).
    cl_abap_unit_assert=>assert_equals( act = result-steps exp = 2 ).
    cl_abap_unit_assert=>assert_equals( act = result-input_tokens exp = 30 ).
    cl_abap_unit_assert=>assert_equals( act = result-output_tokens exp = 7 ).
    " Log start is committed before each HTTP call
    cl_abap_unit_assert=>assert_equals( act = double->trace exp = `ASPESXASPES` ).
    cl_abap_unit_assert=>assert_equals( act = double->context-direction exp = 'O' ).
    cl_abap_unit_assert=>assert_equals( act = double->context-access_id exp = 'P1' ).
    " One id connects the run with the audit of its tools
    cl_abap_unit_assert=>assert_equals( act = double->context-trace_id exp = result-run_id ).
    cl_abap_unit_assert=>assert_equals( act = double->log[ 2 ]-run_id exp = result-run_id ).
    cl_abap_unit_assert=>assert_equals( act = double->log[ 2 ]-step_no exp = 2 ).
  ENDMETHOD.
  METHOD conversation_only_grows.
    run( ).
    DATA(first) = double->requests[ 1 ].
    " Without the closing brackets the first request is the beginning of the second one
    DATA(prefix) = substring( val = first len = strlen( first ) - 2 ).
    cl_abap_unit_assert=>assert_equals( act = substring( val = double->requests[ 2 ] len = strlen( prefix ) ) exp = prefix ).
    cl_abap_unit_assert=>assert_equals(
      act = substring( val = double->requests[ 2 ] off = strlen( prefix ) )
      exp = `,{"role":"assistant","content":[{"type":"tool_use","id":"t1","name":"find","input":{"id":17}}]},` &&
            `{"role":"user","content":[{"type":"tool_result","tool_use_id":"t1","content":"{\"items\":[201]}"}]}]}` ).
  ENDMETHOD.
  METHOD describes_result_fields.
    double->tools = VALUE #( ( name = `find` description = `Finds` input_schema = `{}`
                               output_schema = `{"description":"A open"}` ) ).
    run( ).
    cl_abap_unit_assert=>assert_differs(
      act = find( val = double->requests[ 1 ]
                  sub = `"description":"Finds\n\nJSON schema of the result: {\"description\":\"A open\"}"` )
      exp = -1 ).
  ENDMETHOD.
  METHOD tool_error_goes_to_model.
    double->outcome = VALUE #( status = 'B' message = `Filter missing` ).
    cl_abap_unit_assert=>assert_equals( act = run( )-status exp = 'S' ).
    cl_abap_unit_assert=>assert_differs( act = find( val = double->requests[ 2 ]
      sub = `"content":"Filter missing","is_error":true` ) exp = -1 ).
  ENDMETHOD.
  METHOD unavailable_tool.
    double->outcome = VALUE #( status = 'N' ).
    run( ).
    cl_abap_unit_assert=>assert_differs( act = find( val = double->requests[ 2 ]
      sub = `"content":"Unknown tool find","is_error":true` ) exp = -1 ).
  ENDMETHOD.
  METHOD not_allowed.
    double->allowed = abap_false.
    assert_no_call( 'N' ).
  ENDMETHOD.
  METHOD too_long_name.
    DATA(result) = cut->run( process = `P1` && repeat( val = ` ` occ = 30 ) && `X` input = `x` ).
    cl_abap_unit_assert=>assert_equals( act = result-status exp = 'N' ).
  ENDMETHOD.
  METHOD configuration_missing.
    double->config_missing = abap_true.
    assert_no_call( 'D' ).
  ENDMETHOD.
  METHOD no_usable_tool.
    CLEAR double->tools.
    assert_no_call( 'N' ).
  ENDMETHOD.
  METHOD mandatory_tool_missing.
    double->mandatory = VALUE #( ( 'find' ) ( 'other' ) ).
    assert_no_call( 'M' ).
    cl_abap_unit_assert=>assert_equals( act = run( )-message
                                        exp = `You cannot use these mandatory tools of the process: other.` ).
  ENDMETHOD.
  METHOD step_limit.
    double->config-process-max_steps = 2.
    double->responses = VALUE #( ( tool_use ) ).
    DATA(result) = run( ).
    cl_abap_unit_assert=>assert_equals( act = result-status exp = 'L' ).
    cl_abap_unit_assert=>assert_equals( act = result-steps exp = 2 ).
    cl_abap_unit_assert=>assert_equals( act = double->trace exp = `ASPESXASPES` ). " no tool after the last call
  ENDMETHOD.
  METHOD token_limit.
    double->config-process-max_tokens = 15.
    cl_abap_unit_assert=>assert_equals( act = run( )-status exp = 'T' ).
    cl_abap_unit_assert=>assert_equals( act = double->trace exp = `ASPES` ).
  ENDMETHOD.
  METHOD refused.
    double->responses = VALUE #( ( `{"content":[],"stop_reason":"refusal"}` ) ).
    cl_abap_unit_assert=>assert_equals( act = run( )-status exp = 'R' ).
  ENDMETHOD.
  METHOD cut_off.
    double->responses = VALUE #( ( `{"content":[{"type":"text","text":"Ord"}],"stop_reason":"max_tokens"}` ) ).
    DATA(result) = run( ).
    cl_abap_unit_assert=>assert_equals( act = result-status exp = 'C' ).
    cl_abap_unit_assert=>assert_equals( act = result-text exp = `Ord` ).
  ENDMETHOD.
  METHOD connection_fails.
    double->no_connection = abap_true.
    DATA(result) = run( ).
    cl_abap_unit_assert=>assert_equals( act = result-status exp = 'X' ).
    cl_abap_unit_assert=>assert_equals( act = result-message exp = `No connection` ).
    cl_abap_unit_assert=>assert_equals( act = double->log[ 1 ]-outcome exp = 'X' ).
    cl_abap_unit_assert=>assert_equals( act = double->log[ 1 ]-error_type exp = 'connection' ).
  ENDMETHOD.
  METHOD answer_has_real_values.
    double->hides_customer = abap_true.
    double->responses = VALUE #( ( tool_use ) ).
    cl_abap_unit_assert=>assert_equals( act = run( )-text exp = `Found Miller (17)` ).
    cl_abap_unit_assert=>assert_equals( act = find( val = double->requests[ 2 ] sub = `Miller` ) exp = -1 ).
  ENDMETHOD.
  METHOD known_values_stay_here.
    double->tools[ 1 ]-is_protected = abap_true.
    double->responses = VALUE #( ( answer ) ).
    cut->run( process      = `P1`
              input        = `Orders of Miller, number 17?`
              known_values = VALUE #( ( type = 'CUSTOMER' value = `17` name = `Miller` ) ) ).
    cl_abap_unit_assert=>assert_char_cp( act = double->requests[ 1 ] exp = `*Orders of CUSTOMER_*, number CUSTOMER_*?*` ).
    cl_abap_unit_assert=>assert_equals( act = find( val = double->requests[ 1 ] sub = `Miller` ) exp = -1 ).
  ENDMETHOD.
  METHOD known_values_not_protected.
    " The tools would not understand the placeholders
    double->responses = VALUE #( ( answer ) ).
    cut->run( process      = `P1`
              input        = `Orders of 17?`
              known_values = VALUE #( ( type = 'CUSTOMER' value = `17` ) ) ).
    cl_abap_unit_assert=>assert_char_cp( act = double->requests[ 1 ] exp = `*Orders of 17?*` ).
  ENDMETHOD.
  METHOD known_value_with_bad_type.
    double->tools[ 1 ]-is_protected = abap_true.
    DATA(result) = cut->run( process      = `P1`
                             input        = `Orders of 17?`
                             known_values = VALUE #( ( type = 'my type' value = `17` ) ) ).
    cl_abap_unit_assert=>assert_equals( act = result-status exp = 'D' ).
    cl_abap_unit_assert=>assert_initial( double->trace ).
  ENDMETHOD.
ENDCLASS.
