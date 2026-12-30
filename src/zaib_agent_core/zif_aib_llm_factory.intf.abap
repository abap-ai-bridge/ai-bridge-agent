"! Creates the format of the provider
INTERFACE zif_aib_llm_factory PUBLIC.
  CONSTANTS:
    BEGIN OF api_format,
      anthropic TYPE c LENGTH 1 VALUE 'A', " Anthropic Messages
      openai    TYPE c LENGTH 1 VALUE 'O', " OpenAI Responses
    END OF api_format.
  METHODS create
    IMPORTING connection    TYPE zaib_llm_conn
    RETURNING VALUE(result) TYPE REF TO zif_aib_llm
    RAISING   zcx_aib_llm.
ENDINTERFACE.
