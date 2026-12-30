CLASS zcl_aib_llm_factory DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES zif_aib_llm_factory.
    METHODS constructor
      IMPORTING transport TYPE REF TO zif_aib_llm_transport.
  PRIVATE SECTION.
    DATA transport TYPE REF TO zif_aib_llm_transport.
ENDCLASS.
CLASS zcl_aib_llm_factory IMPLEMENTATION.
  METHOD constructor.
    me->transport = transport.
  ENDMETHOD.
  METHOD zif_aib_llm_factory~create.
    CASE connection-api_format.
      WHEN zif_aib_llm_factory=>api_format-anthropic.
        result = NEW zcl_aib_llm_anthropic( transport ).
      WHEN zif_aib_llm_factory=>api_format-openai.
        result = NEW zcl_aib_llm_openai( transport ).
      WHEN OTHERS.
        RAISE EXCEPTION TYPE zcx_aib_llm
          EXPORTING message    = |Connection { connection-conn_id } has an unknown API format.|
                    error_type = `configuration`.
    ENDCASE.
  ENDMETHOD.
ENDCLASS.
