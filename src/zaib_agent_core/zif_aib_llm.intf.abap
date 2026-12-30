"! A language model, independent of the provider.
"! The conversation is a table of JSON items in the format of the provider. It only grows: items of the model
"! go back unchanged, including its reasoning. Providers reject a conversation that was changed.
INTERFACE zif_aib_llm PUBLIC.
  CONSTANTS:
    BEGIN OF outcome,
      answer  TYPE c LENGTH 1 VALUE 'S', " final text
      tools   TYPE c LENGTH 1 VALUE 'U', " the model wants to use tools
      cut_off TYPE c LENGTH 1 VALUE 'C', " maximum output length reached
      refused TYPE c LENGTH 1 VALUE 'R', " the model or a filter of the provider declined
    END OF outcome.
  TYPES:
    tt_item TYPE STANDARD TABLE OF string WITH EMPTY KEY,
    BEGIN OF ty_request,
      model        TYPE zaib_llm_model,
      connection   TYPE zaib_llm_conn,
      instructions TYPE string,
      tools        TYPE zif_aib_invoker=>tt_tool,
      conversation TYPE tt_item,
    END OF ty_request,
    BEGIN OF ty_tool_call,
      id        TYPE string,
      name      TYPE string,
      args_json TYPE string,
    END OF ty_tool_call,
    tt_tool_call TYPE STANDARD TABLE OF ty_tool_call WITH EMPTY KEY,
    BEGIN OF ty_tool_result,
      id       TYPE string,
      text     TYPE string,
      is_error TYPE abap_bool,
    END OF ty_tool_result,
    tt_tool_result TYPE STANDARD TABLE OF ty_tool_result WITH EMPTY KEY,
    BEGIN OF ty_reply,
      outcome       TYPE c LENGTH 1,
      text          TYPE string,
      tool_calls    TYPE tt_tool_call,
      items         TYPE tt_item,  " append them to the conversation as they are
      input_tokens  TYPE i,        " including tokens read from a cache
      output_tokens TYPE i,
      http_status   TYPE i,
    END OF ty_reply.
  METHODS user_message
    IMPORTING text          TYPE string
    RETURNING VALUE(result) TYPE tt_item.
  "! All results of one reply together
  METHODS tool_results
    IMPORTING results       TYPE tt_tool_result
    RETURNING VALUE(result) TYPE tt_item.
  METHODS complete
    IMPORTING request       TYPE ty_request
    RETURNING VALUE(result) TYPE ty_reply
    RAISING   zcx_aib_llm.
ENDINTERFACE.
