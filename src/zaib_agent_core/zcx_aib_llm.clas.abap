"! Error of a model call. The text may be shown to the caller, it never contains the API key.
CLASS zcx_aib_llm DEFINITION PUBLIC INHERITING FROM cx_static_check FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    DATA message TYPE string READ-ONLY.
    "! Short reason for the log, e.g. rate_limit_error
    DATA error_type TYPE string READ-ONLY.
    "! 0 = no answer from the provider
    DATA http_status TYPE i READ-ONLY.
    METHODS constructor
      IMPORTING message     TYPE string OPTIONAL
                error_type  TYPE string OPTIONAL
                http_status TYPE i OPTIONAL
                previous    TYPE REF TO cx_root OPTIONAL.
    METHODS get_text REDEFINITION.
ENDCLASS.
CLASS zcx_aib_llm IMPLEMENTATION.
  METHOD constructor ##ADT_SUPPRESS_GENERATION.
    super->constructor( previous = previous ).
    me->message = message.
    me->error_type = error_type.
    me->http_status = http_status.
  ENDMETHOD.
  METHOD get_text.
    result = message.
  ENDMETHOD.
ENDCLASS.
