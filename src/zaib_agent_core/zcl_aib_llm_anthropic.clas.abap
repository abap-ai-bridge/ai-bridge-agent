"! Anthropic Messages API
CLASS zcl_aib_llm_anthropic DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES zif_aib_llm.
    CONSTANTS api_version TYPE string VALUE `2026-10-21`.
    CONSTANTS default_path TYPE string VALUE `/v1/messages`.
    CONSTANTS default_max_output TYPE i VALUE 16000.
    METHODS constructor
      IMPORTING transport TYPE REF TO zif_aib_llm_transport.
  PRIVATE SECTION.
    DATA transport TYPE REF TO zif_aib_llm_transport.
    METHODS build_body
      IMPORTING request       TYPE zif_aib_llm=>ty_request
      RETURNING VALUE(result) TYPE string.
    METHODS read_reply
      IMPORTING json          TYPE REF TO zcl_aib_json
                http_status   TYPE i
      RETURNING VALUE(result) TYPE zif_aib_llm=>ty_reply
      RAISING   zcx_aib_llm.
ENDCLASS.
CLASS zcl_aib_llm_anthropic IMPLEMENTATION.
  METHOD constructor.
    me->transport = transport.
  ENDMETHOD.

  METHOD zif_aib_llm~user_message.
    APPEND |\{"role":"user","content":{ zcl_aib_json=>quote( text ) }\}| TO result.
  ENDMETHOD.

  METHOD zif_aib_llm~tool_results.
    DATA blocks TYPE STANDARD TABLE OF string WITH EMPTY KEY.
    LOOP AT results INTO DATA(tool_result).
      DATA(block) = |\{"type":"tool_result","tool_use_id":{ zcl_aib_json=>quote( tool_result-id ) },| &&
                    |"content":{ zcl_aib_json=>quote( tool_result-text ) }|.
      IF tool_result-is_error = abap_true.
        block = block && `,"is_error":true`.
      ENDIF.
      APPEND block && `}` TO blocks.
    ENDLOOP.
    " The API wants all results of one reply in one message
    APPEND `{"role":"user","content":[` && concat_lines_of( table = blocks sep = `,` ) && `]}` TO result.
  ENDMETHOD.

  METHOD zif_aib_llm~complete.
    DATA(response) = transport->post( VALUE #(
      connection = request-connection
      path       = default_path
      headers    = VALUE #( ( name = `anthropic-version` value = api_version ) )
      key_header = VALUE #( name = `x-api-key` )
      body       = build_body( request ) ) ).
    result = read_reply( json        = zcl_aib_llm_response=>parse( response )
                         http_status = response-http_status ).
  ENDMETHOD.

  METHOD build_body.
    DATA tools TYPE STANDARD TABLE OF string WITH EMPTY KEY.
    DATA(max_output) = COND i( WHEN request-model-max_output > 0 THEN request-model-max_output
                               ELSE default_max_output ).
    " cache_control: each step sends the whole conversation again, the known part is cheaper from the cache
    result = |\{"model":{ zcl_aib_json=>quote( CONV #( request-model-model_id ) ) },"max_tokens":{ max_output },| &&
             `"cache_control":{"type":"ephemeral"}`.
    IF request-model-effort IS NOT INITIAL.
      result = result && |,"output_config":\{"effort":{ zcl_aib_json=>quote( CONV #( request-model-effort ) ) }\}|.
    ENDIF.
    IF request-instructions IS NOT INITIAL.
      result = result && `,"system":` && zcl_aib_json=>quote( request-instructions ).
    ENDIF.
    LOOP AT request-tools INTO DATA(tool).
      APPEND |\{"name":{ zcl_aib_json=>quote( tool-name ) },"description":{ zcl_aib_json=>quote( tool-description ) },| &&
             |"input_schema":{ tool-input_schema }\}| TO tools.
    ENDLOOP.
    IF tools IS NOT INITIAL.
      result = result && `,"tools":[` && concat_lines_of( table = tools sep = `,` ) && `]`.
    ENDIF.
    result = result && `,"messages":[` && concat_lines_of( table = request-conversation sep = `,` ) && `]}`.
  ENDMETHOD.

  METHOD read_reply.
    DATA(usage) = json->child( name = `usage` ).
    IF usage-id <> 0.
      result-output_tokens = zcl_aib_llm_response=>read_number( json = json parent_id = usage-id name = `output_tokens` ).
      " input_tokens counts only what did not go through the cache
      result-input_tokens =
        zcl_aib_llm_response=>read_number( json = json parent_id = usage-id name = `input_tokens` ) +
        zcl_aib_llm_response=>read_number( json = json parent_id = usage-id name = `cache_creation_input_tokens` ) +
        zcl_aib_llm_response=>read_number( json = json parent_id = usage-id name = `cache_read_input_tokens` ).
    ENDIF.
    result-http_status = http_status.

    DATA(content) = json->child( name = `content` ).
    IF content-id <> 0.
      LOOP AT json->children( content-id ) INTO DATA(block).
        CASE json->child( parent_id = block-id name = `type` )-value.
          WHEN `text`.
            result-text = result-text && json->child( parent_id = block-id name = `text` )-value.
          WHEN `tool_use`.
            APPEND VALUE #( id        = json->child( parent_id = block-id name = `id` )-value
                            name      = json->child( parent_id = block-id name = `name` )-value
                            args_json = json->to_json( json->child( parent_id = block-id name = `input` )-id )
                          ) TO result-tool_calls.
        ENDCASE.
      ENDLOOP.
      APPEND `{"role":"assistant","content":` && json->to_json( content-id ) && `}` TO result-items.
    ENDIF.

    DATA(stop_reason) = json->child( name = `stop_reason` )-value.
    CASE stop_reason.
      WHEN `end_turn` OR `stop_sequence`.
        result-outcome = zif_aib_llm=>outcome-answer.
      WHEN `tool_use`.
        result-outcome = zif_aib_llm=>outcome-tools.
      WHEN `max_tokens` OR `model_context_window_exceeded`.
        result-outcome = zif_aib_llm=>outcome-cut_off.
      WHEN `refusal`.
        result-outcome = zif_aib_llm=>outcome-refused.
      WHEN OTHERS.
        zcl_aib_llm_response=>unexpected( http_status = http_status detail = |stop_reason { stop_reason }| ).
    ENDCASE.
    " Only a complete reply may start tools, the input of a cut off one can be incomplete
    IF result-outcome <> zif_aib_llm=>outcome-tools.
      CLEAR result-tool_calls.
    ENDIF.
  ENDMETHOD.
ENDCLASS.
