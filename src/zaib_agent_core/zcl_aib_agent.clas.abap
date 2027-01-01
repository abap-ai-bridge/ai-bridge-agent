"! Loop of a process: ask the model, run the tools it wants, give it the results, until it answers.
CLASS zcl_aib_agent DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES zif_aib_agent.
    CONSTANTS default_max_steps TYPE i VALUE 10.
    CONSTANTS default_max_tokens TYPE i VALUE 200000.
    METHODS constructor
      IMPORTING auth        TYPE REF TO zif_aib_agent_auth
                store       TYPE REF TO zif_aib_agent_store
                llm_factory TYPE REF TO zif_aib_llm_factory
                catalog     TYPE REF TO zif_aib_catalog
                invoker     TYPE REF TO zif_aib_invoker
                tx          TYPE REF TO zif_aib_tx.
  PRIVATE SECTION.
    DATA auth        TYPE REF TO zif_aib_agent_auth.
    DATA store       TYPE REF TO zif_aib_agent_store.
    DATA llm_factory TYPE REF TO zif_aib_llm_factory.
    DATA catalog     TYPE REF TO zif_aib_catalog.
    DATA invoker     TYPE REF TO zif_aib_invoker.
    DATA tx          TYPE REF TO zif_aib_tx.
    METHODS missing_tools
      IMPORTING process       TYPE zaib_process-access_id
                tools         TYPE zif_aib_invoker=>tt_tool
      RETURNING VALUE(result) TYPE string.
    METHODS hide_known_values
      IMPORTING input         TYPE string
                known_values  TYPE zif_aib_agent=>tt_known_value
                vault         TYPE REF TO zif_aib_vault
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_aib_tool.
    "! The providers have no field for the output schema. Without it the model does not know the meaning of
    "! result fields, for example of status codes, and guesses.
    METHODS describe_results
      IMPORTING tools         TYPE zif_aib_invoker=>tt_tool
      RETURNING VALUE(result) TYPE zif_aib_invoker=>tt_tool.
    METHODS loop_until_answer
      IMPORTING llm     TYPE REF TO zif_aib_llm
                config  TYPE zif_aib_agent_store=>ty_config
                context TYPE zif_aib_invoker=>ty_context
                tools   TYPE zif_aib_invoker=>tt_tool
                input   TYPE string
      CHANGING  result  TYPE zif_aib_agent=>ty_result.
    "! One model call with its log entry
    METHODS ask
      IMPORTING llm           TYPE REF TO zif_aib_llm
                request       TYPE zif_aib_llm=>ty_request
                process       TYPE zaib_process-access_id
                run_id        TYPE zaib_llm_run-run_id
                step          TYPE i
      RETURNING VALUE(result) TYPE zif_aib_llm=>ty_reply
      RAISING   zcx_aib_llm.
    METHODS run_tools
      IMPORTING context       TYPE zif_aib_invoker=>ty_context
                tool_calls    TYPE zif_aib_llm=>tt_tool_call
      RETURNING VALUE(result) TYPE zif_aib_llm=>tt_tool_result.
    METHODS new_id
      RETURNING VALUE(result) TYPE sysuuid_x16
      RAISING   zcx_aib_llm.
ENDCLASS.
CLASS zcl_aib_agent IMPLEMENTATION.
  METHOD constructor.
    me->auth        = auth.
    me->store       = store.
    me->llm_factory = llm_factory.
    me->catalog     = catalog.
    me->invoker     = invoker.
    me->tx          = tx.
  ENDMETHOD.

  METHOD zif_aib_agent~run.
    DATA access_id TYPE zaib_process-access_id.
    IF strlen( process ) <= 30.
      access_id = to_upper( process ).
    ENDIF.
    IF access_id IS INITIAL OR auth->may_run( access_id ) = abap_false.
      result-status = zif_aib_agent=>status-not_allowed.
      result-message = |You may not run process { process }.|.
      RETURN.
    ENDIF.
    TRY.
        result-run_id = new_id( ).
        DATA(config) = store->read_config( access_id ).
        DATA(llm) = llm_factory->create( config-connection ).
      CATCH zcx_aib_llm INTO DATA(config_error).
        result-status = zif_aib_agent=>status-config.
        result-message = config_error->get_text( ).
        RETURN.
    ENDTRY.

    DATA(context) = VALUE zif_aib_invoker=>ty_context( direction = zif_aib_invoker=>direction-outbound
                                                       access_id = access_id
                                                       caller    = config-model-model_id
                                                       trace_id  = result-run_id
                                                       " The placeholders are only valid for this run
                                                       vault     = NEW zcl_aib_vault( ) ).
    DATA(tools) = invoker->list( context ).
    DATA(missing) = missing_tools( process = access_id tools = tools ).
    IF missing IS NOT INITIAL.
      result-status = zif_aib_agent=>status-missing_tool.
      result-message = |You cannot use these mandatory tools of the process: { missing }.|.
      RETURN.
    ENDIF.
    IF tools IS INITIAL. " covers status, lock and kind of the access point too
      result-status = zif_aib_agent=>status-not_allowed.
      result-message = |Process { access_id } has no tool that you can use, is not released or is locked.|.
      RETURN.
    ENDIF.
    TRY.
        DATA(safe_input) = COND string( WHEN line_exists( tools[ is_protected = abap_true ] )
                                        THEN hide_known_values( input        = input
                                                                known_values = known_values
                                                                vault        = context-vault )
                                        ELSE input ).
      CATCH zcx_aib_tool INTO DATA(value_error).
        result-status = zif_aib_agent=>status-config.
        result-message = value_error->get_text( ).
        RETURN.
    ENDTRY.
    loop_until_answer( EXPORTING llm     = llm
                                 config  = config
                                 context = context
                                 tools   = tools
                                 input   = safe_input
                       CHANGING  result  = result ).
    " The caller belongs to the system and gets the real values
    result-text = context-vault->reveal( result-text ).
  ENDMETHOD.

  METHOD hide_known_values.
    result = input.
    LOOP AT known_values INTO DATA(known_value).
      result = vault->hide_in_text( text  = result
                                    type  = known_value-type
                                    value = known_value-value
                                    name  = known_value-name ).
    ENDLOOP.
  ENDMETHOD.

  METHOD missing_tools.
    DATA names TYPE STANDARD TABLE OF string WITH EMPTY KEY.
    LOOP AT catalog->read_mandatory( process ) INTO DATA(tool_name).
      IF NOT line_exists( tools[ name = tool_name ] ).
        APPEND CONV string( tool_name ) TO names.
      ENDIF.
    ENDLOOP.
    result = concat_lines_of( table = names sep = `, ` ).
  ENDMETHOD.

  METHOD describe_results.
    LOOP AT tools INTO DATA(tool).
      IF tool-output_schema IS NOT INITIAL.
        tool-description = |{ tool-description }\n\nJSON schema of the result: { tool-output_schema }|.
      ENDIF.
      APPEND tool TO result.
    ENDLOOP.
  ENDMETHOD.

  METHOD loop_until_answer.
    DATA(max_steps) = COND i( WHEN config-process-max_steps > 0 THEN config-process-max_steps
                              ELSE default_max_steps ).
    DATA(max_tokens) = COND i( WHEN config-process-max_tokens > 0 THEN config-process-max_tokens
                               ELSE default_max_tokens ).
    DATA(request) = VALUE zif_aib_llm=>ty_request( model        = config-model
                                                   connection   = config-connection
                                                   instructions = invoker->get_instructions( context )
                                                   tools        = describe_results( tools )
                                                   conversation = llm->user_message( input ) ).
    DO.
      result-steps = result-steps + 1.
      TRY.
          DATA(reply) = ask( llm     = llm
                             request = request
                             process = config-process-access_id
                             run_id  = result-run_id
                             step    = result-steps ).
        CATCH zcx_aib_llm INTO DATA(error).
          result-status = zif_aib_agent=>status-failure.
          result-message = error->get_text( ).
          RETURN.
      ENDTRY.
      result-input_tokens = result-input_tokens + reply-input_tokens.
      result-output_tokens = result-output_tokens + reply-output_tokens.
      APPEND LINES OF reply-items TO request-conversation.

      CASE reply-outcome.
        WHEN zif_aib_llm=>outcome-answer.
          result-status = zif_aib_agent=>status-success.
          result-text = reply-text.
          RETURN.
        WHEN zif_aib_llm=>outcome-cut_off.
          result-status = zif_aib_agent=>status-cut_off.
          result-text = reply-text.
          result-message = `The answer reached the maximum output length of the model.`.
          RETURN.
        WHEN zif_aib_llm=>outcome-refused.
          result-status = zif_aib_agent=>status-refused.
          result-message = `The model declined the request.`.
          RETURN.
      ENDCASE.
      " Check the limits before the tools run: their results would never reach the model
      IF result-steps >= max_steps.
        result-status = zif_aib_agent=>status-steps.
        result-message = |Stopped after { max_steps } model calls without an answer.|.
        RETURN.
      ENDIF.
      IF result-input_tokens + result-output_tokens >= max_tokens.
        result-status = zif_aib_agent=>status-tokens.
        result-message = |Stopped, the run used more than { max_tokens } tokens.|.
        RETURN.
      ENDIF.
      APPEND LINES OF llm->tool_results( run_tools( context = context tool_calls = reply-tool_calls ) )
        TO request-conversation.
    ENDDO.
  ENDMETHOD.

  METHOD ask.
    DATA(entry) = VALUE zaib_llm_run( call_id   = new_id( )
                                      run_id    = run_id
                                      step_no   = step
                                      access_id = process
                                      uname     = sy-uname
                                      conn_id   = request-connection-conn_id
                                      model_id  = request-model-model_id ).
    " Committed before the call: if it dumps, an entry without an end time remains
    store->start_call( entry ).
    tx->save_log( ).
    TRY.
        result = llm->complete( request ).
        entry-outcome       = result-outcome.
        entry-http_status   = result-http_status.
        entry-input_tokens  = result-input_tokens.
        entry-output_tokens = result-output_tokens.
      CATCH zcx_aib_llm INTO DATA(error).
        entry-outcome     = zif_aib_agent=>status-failure.
        entry-http_status = error->http_status.
        entry-error_type  = error->error_type.
    ENDTRY.
    store->finish_call( entry ).
    tx->save_log( ).
    IF error IS BOUND.
      RAISE EXCEPTION error.
    ENDIF.
  ENDMETHOD.

  METHOD run_tools.
    LOOP AT tool_calls INTO DATA(tool_call).
      DATA(outcome) = invoker->call( context   = context
                                     tool      = tool_call-name
                                     args_json = tool_call-args_json ).
      APPEND VALUE #(
        id       = tool_call-id
        text     = COND #( WHEN outcome-status = zif_aib_invoker=>status-success THEN outcome-json
                           WHEN outcome-status = zif_aib_invoker=>status-unavail THEN |Unknown tool { tool_call-name }|
                           ELSE outcome-message )
        is_error = xsdbool( outcome-status <> zif_aib_invoker=>status-success ) ) TO result.
    ENDLOOP.
  ENDMETHOD.

  METHOD new_id.
    TRY.
        result = cl_system_uuid=>create_uuid_x16_static( ).
      CATCH cx_uuid_error INTO DATA(uuid_error).
        RAISE EXCEPTION TYPE zcx_aib_llm EXPORTING message = `Internal error.` previous = uuid_error.
    ENDTRY.
  ENDMETHOD.
ENDCLASS.
