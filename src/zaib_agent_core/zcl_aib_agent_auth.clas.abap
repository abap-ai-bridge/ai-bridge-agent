CLASS zcl_aib_agent_auth DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES zif_aib_agent_auth.
ENDCLASS.
CLASS zcl_aib_agent_auth IMPLEMENTATION.
  METHOD zif_aib_agent_auth~may_run.
    AUTHORITY-CHECK OBJECT 'ZAIB_PROC'
      ID 'ZAIB_PNAM' FIELD process
      ID 'ACTVT'     FIELD '16'.
    result = xsdbool( sy-subrc = 0 ).
  ENDMETHOD.
ENDCLASS.
