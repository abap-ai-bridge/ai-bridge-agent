"! Runs a process: the model answers and uses the tools of the process with the authorizations of the user.
"! COMMITs and ROLLBACKs after each step. Never call it inside a transaction or a RAP handler.
INTERFACE zif_aib_agent PUBLIC.
  CONSTANTS:
    BEGIN OF status,
      success      TYPE c LENGTH 1 VALUE 'S',
      not_allowed  TYPE c LENGTH 1 VALUE 'N', " no authorization, not released, locked or no usable tool
      missing_tool TYPE c LENGTH 1 VALUE 'M', " the user cannot use a mandatory tool
      config       TYPE c LENGTH 1 VALUE 'D', " configuration is incomplete
      steps        TYPE c LENGTH 1 VALUE 'L', " maximum number of model calls reached
      tokens       TYPE c LENGTH 1 VALUE 'T', " maximum number of tokens reached
      cut_off      TYPE c LENGTH 1 VALUE 'C', " answer too long, TEXT is incomplete
      refused      TYPE c LENGTH 1 VALUE 'R', " the model declined
      failure      TYPE c LENGTH 1 VALUE 'X', " the call to the provider failed
    END OF status.
  TYPES:
    BEGIN OF ty_result,
      status        TYPE c LENGTH 1,
      text          TYPE string, " answer of the model
      message       TYPE string, " reason if status is not S
      run_id        TYPE zaib_llm_run-run_id, " also TRACE_ID in ZAIB_AUDIT
      steps         TYPE i,
      input_tokens  TYPE i,
      output_tokens TYPE i,
    END OF ty_result.
  "! Raises no exception, every outcome is a status
  METHODS run
    IMPORTING process       TYPE string
              input         TYPE string
    RETURNING VALUE(result) TYPE ty_result.
ENDINTERFACE.
