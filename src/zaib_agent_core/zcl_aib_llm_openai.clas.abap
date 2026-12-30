"! OpenAI Responses API. Always with store = false, the provider keeps no conversation.
CLASS zcl_aib_llm_openai DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES zif_aib_llm.
    CONSTANTS default_path TYPE string VALUE `/v1/responses`.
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
CLASS zcl_aib_llm_openai IMPLEMENTATION.
  METHOD constructor.
    me->transport = transport.
  ENDMETHOD.

  METHOD zif_aib_llm~user_message.
    APPEND |\{"role":"user","content":{ zcl_aib_json=>quote( text ) }\}| TO result.
  ENDMETHOD.

  METHOD zif_aib_llm~tool_results.
    LOOP AT results INTO DATA(tool_result).
      " The format has no error flag, the model has to see it in the text
      DATA(text) = COND string( WHEN tool_result-is_error = abap_true THEN |Error: { tool_result-text }|
                                ELSE tool_result-text ).
      APPEND |\{"type":"function_call_output","call_id":{ zcl_aib_json=>quote( tool_result-id ) },| &&
             |"output":{ zcl_aib_json=>quote( text ) }\}| TO result.
    ENDLOOP.
  ENDMETHOD.

  METHOD zif_aib_llm~complete.
    DATA(response) = transport->post( VALUE #(
      connection = request-connection
      path       = default_path
      key_header = VALUE #( name = `Authorization` value = `Bearer ` )
      body       = build_body( request ) ) ).
    result = read_reply( json        = zcl_aib_llm_response=>parse( response )
                         http_status = response-http_status ).
  ENDMETHOD.

  METHOD build_body.
    DATA tools TYPE STANDARD TABLE OF string WITH EMPTY KEY.
    DATA(max_output) = COND i( WHEN request-model-max_output > 0 THEN request-model-max_output
                               ELSE default_max_output ).
    result = |\{"model":{ zcl_aib_json=>quote( CONV #( request-model-model_id ) ) },"max_output_tokens":{ max_output },| &&
             `"store":false`.
    IF request-model-effort IS NOT INITIAL.
      " A reasoning model. Without storage its reasoning has to travel with the conversation.
      result = result && |,"reasoning":\{"effort":{ zcl_aib_json=>quote( CONV #( request-model-effort ) ) }\}| &&
               `,"include":["reasoning.encrypted_content"]`.
    ENDIF.
    IF request-instructions IS NOT INITIAL.
      result = result && `,"instructions":` && zcl_aib_json=>quote( request-instructions ).
    ENDIF.
    LOOP AT request-tools INTO DATA(tool).
      " strict = false: the schemas of the tool base have optional fields
      APPEND |\{"type":"function","name":{ zcl_aib_json=>quote( tool-name ) },| &&
             |"description":{ zcl_aib_json=>quote( tool-description ) },| &&
             |"parameters":{ tool-input_schema },"strict":false\}| TO tools.
    ENDLOOP.
    IF tools IS NOT INITIAL.
      result = result && `,"tools":[` && concat_lines_of( table = tools sep = `,` ) && `]`.
    ENDIF.
    result = result && `,"input":[` && concat_lines_of( table = request-conversation sep = `,` ) && `]}`.
  ENDMETHOD.

  METHOD read_reply.
    DATA is_refused TYPE abap_bool.
    DATA(usage) = json->child( name = `usage` ).
    IF usage-id <> 0.
      result-input_tokens = zcl_aib_llm_response=>read_number( json = json parent_id = usage-id name = `input_tokens` ).
      result-output_tokens = zcl_aib_llm_response=>read_number( json = json parent_id = usage-id name = `output_tokens` ).
    ENDIF.
    result-http_status = http_status.

    DATA(output) = json->child( name = `output` ).
    IF output-id <> 0.
      LOOP AT json->children( output-id ) INTO DATA(item).
        APPEND json->to_json( item-id ) TO result-items.
        CASE json->child( parent_id = item-id name = `type` )-value.
          WHEN `function_call`.
            APPEND VALUE #( id        = json->child( parent_id = item-id name = `call_id` )-value
                            name      = json->child( parent_id = item-id name = `name` )-value
                            args_json = json->child( parent_id = item-id name = `arguments` )-value
                          ) TO result-tool_calls.
          WHEN `message`.
            DATA(content) = json->child( parent_id = item-id name = `content` ).
            IF content-id = 0.
              CONTINUE.
            ENDIF.
            LOOP AT json->children( content-id ) INTO DATA(part).
              CASE json->child( parent_id = part-id name = `type` )-value.
                WHEN `output_text`.
                  result-text = result-text && json->child( parent_id = part-id name = `text` )-value.
                WHEN `refusal`.
                  is_refused = abap_true.
                  result-text = result-text && json->child( parent_id = part-id name = `refusal` )-value.
              ENDCASE.
            ENDLOOP.
        ENDCASE.
      ENDLOOP.
    ENDIF.

    DATA(status) = json->child( name = `status` )-value.
    CASE status.
      WHEN `completed`.
        result-outcome = COND #( WHEN is_refused = abap_true THEN zif_aib_llm=>outcome-refused
                                 WHEN result-tool_calls IS NOT INITIAL THEN zif_aib_llm=>outcome-tools
                                 ELSE zif_aib_llm=>outcome-answer ).
      WHEN `incomplete`.
        DATA(details) = json->child( name = `incomplete_details` ).
        IF details-id <> 0 AND json->child( parent_id = details-id name = `reason` )-value = `content_filter`.
          result-outcome = zif_aib_llm=>outcome-refused.
        ELSE.
          result-outcome = zif_aib_llm=>outcome-cut_off.
        ENDIF.
      WHEN OTHERS.
        zcl_aib_llm_response=>unexpected( http_status = http_status detail = |status { status }| ).
    ENDCASE.
    " Only a complete reply may start tools, the input of a cut off one can be incomplete
    IF result-outcome <> zif_aib_llm=>outcome-tools.
      CLEAR result-tool_calls.
    ENDIF.
  ENDMETHOD.
ENDCLASS.
