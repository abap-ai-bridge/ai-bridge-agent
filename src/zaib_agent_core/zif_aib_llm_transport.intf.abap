"! HTTP call to a provider. Implemented outside of this package, because ABAP Cloud on 2023
"! has no released class that supplies a destination.
INTERFACE zif_aib_llm_transport PUBLIC.
  CONSTANTS:
    BEGIN OF auth_mode,
      own_key     TYPE c LENGTH 1 VALUE 'K', " API key of this connection
      destination TYPE c LENGTH 1 VALUE 'D', " the destination signs in, e.g. at a gateway
    END OF auth_mode.
  TYPES:
    BEGIN OF ty_header,
      name  TYPE string,
      value TYPE string,
    END OF ty_header,
    tt_header TYPE STANDARD TABLE OF ty_header WITH EMPTY KEY,
    BEGIN OF ty_request,
      connection TYPE zaib_llm_conn,
      path       TYPE string,     " used if the connection has none
      headers    TYPE tt_header,
      key_header TYPE ty_header,  " the transport appends the API key to VALUE, nobody else sees the key
      body       TYPE string,
    END OF ty_request,
    BEGIN OF ty_response,
      http_status TYPE i,
      body        TYPE xstring,
    END OF ty_response.
  "! Raises only if there is no HTTP response
  METHODS post
    IMPORTING request       TYPE ty_request
    RETURNING VALUE(result) TYPE ty_response
    RAISING   zcx_aib_llm.
ENDINTERFACE.
