"! May the current user run this process? A run costs money, so the right to the tools is not enough.
INTERFACE zif_aib_agent_auth PUBLIC.
  METHODS may_run
    IMPORTING process       TYPE zaib_process-access_id
    RETURNING VALUE(result) TYPE abap_bool.
ENDINTERFACE.
