"! Reads the configuration of a process and logs its model calls. The commit is done by ZIF_AIB_TX.
INTERFACE zif_aib_agent_store PUBLIC.
  TYPES:
    BEGIN OF ty_config,
      process    TYPE zaib_process,
      model      TYPE zaib_llm_model,
      connection TYPE zaib_llm_conn,
    END OF ty_config.
  "! @raising zcx_aib_llm | process, model alias or released connection is missing
  METHODS read_config
    IMPORTING process       TYPE zaib_process-access_id
    RETURNING VALUE(result) TYPE ty_config
    RAISING   zcx_aib_llm.
  "! Never pass prompts or answers
  METHODS start_call
    IMPORTING entry TYPE zaib_llm_run.
  METHODS finish_call
    IMPORTING entry TYPE zaib_llm_run.
ENDINTERFACE.
