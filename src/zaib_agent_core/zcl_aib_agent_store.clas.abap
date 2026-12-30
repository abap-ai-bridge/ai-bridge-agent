CLASS zcl_aib_agent_store DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES zif_aib_agent_store.
  PRIVATE SECTION.
    METHODS fail
      IMPORTING message TYPE string
      RAISING   zcx_aib_llm.
ENDCLASS.
CLASS zcl_aib_agent_store IMPLEMENTATION.
  METHOD zif_aib_agent_store~read_config.
    SELECT SINGLE * FROM zaib_process WHERE access_id = @process INTO @result-process.
    IF sy-subrc <> 0.
      fail( |Process { process } has no entry in ZAIB_PROCESS.| ).
    ENDIF.
    SELECT SINGLE * FROM zaib_llm_model WHERE model_alias = @result-process-model_alias INTO @result-model.
    IF sy-subrc <> 0.
      fail( |This system has no model { result-process-model_alias } in ZAIB_LLM_MODEL.| ).
    ENDIF.
    SELECT SINGLE * FROM zaib_llm_conn WHERE conn_id = @result-model-conn_id INTO @result-connection.
    IF sy-subrc <> 0 OR result-connection-status <> zif_aib_catalog=>status-released.
      fail( |Connection { result-model-conn_id } does not exist or is not released.| ).
    ENDIF.
  ENDMETHOD.

  METHOD zif_aib_agent_store~start_call.
    DATA(new_entry) = entry.
    GET TIME STAMP FIELD new_entry-ts_start.
    INSERT zaib_llm_run FROM @new_entry.
  ENDMETHOD.

  METHOD zif_aib_agent_store~finish_call.
    DATA ended_at TYPE zaib_llm_run-ts_end.
    GET TIME STAMP FIELD ended_at.
    UPDATE zaib_llm_run
      SET ts_end = @ended_at, outcome = @entry-outcome, http_status = @entry-http_status,
          error_type = @entry-error_type, input_tokens = @entry-input_tokens, output_tokens = @entry-output_tokens
      WHERE call_id = @entry-call_id.
  ENDMETHOD.

  METHOD fail.
    RAISE EXCEPTION TYPE zcx_aib_llm EXPORTING message = message error_type = `configuration`.
  ENDMETHOD.
ENDCLASS.
