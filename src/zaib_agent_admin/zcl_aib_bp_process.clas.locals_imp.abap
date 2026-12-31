CLASS lhc_process DEFINITION INHERITING FROM cl_abap_behavior_handler.
  PRIVATE SECTION.
    METHODS get_global_authorizations FOR GLOBAL AUTHORIZATION
      IMPORTING REQUEST requested FOR process RESULT result.
    METHODS get_instance_authorizations FOR INSTANCE AUTHORIZATION
      IMPORTING keys REQUEST requested FOR process RESULT result.
    METHODS precheck_create FOR PRECHECK IMPORTING entities FOR CREATE process.
    METHODS validate_process FOR VALIDATE ON SAVE IMPORTING keys FOR process~validateprocess.
ENDCLASS.
CLASS lhc_process IMPLEMENTATION.
  METHOD get_global_authorizations.
    DATA(allowed) = COND #( WHEN zcl_aib_agent_admin=>may_maintain_process( ) = abap_true
                            THEN if_abap_behv=>auth-allowed ELSE if_abap_behv=>auth-unauthorized ).
    result = VALUE #( %create = allowed %update = allowed %delete = allowed %action-edit = allowed ).
  ENDMETHOD.

  METHOD get_instance_authorizations.
    LOOP AT keys INTO DATA(row).
      DATA(allowed) = COND #( WHEN zcl_aib_agent_admin=>may_maintain_process( row-processid ) = abap_true
                              THEN if_abap_behv=>auth-allowed ELSE if_abap_behv=>auth-unauthorized ).
      APPEND VALUE #( %tky = row-%tky %update = allowed %delete = allowed %action-edit = allowed ) TO result.
    ENDLOOP.
  ENDMETHOD.

  METHOD precheck_create.
    LOOP AT entities INTO DATA(entity) WHERE processid IS NOT INITIAL.
      IF zcl_aib_agent_admin=>may_maintain_process( entity-processid ) = abap_false.
        APPEND VALUE #( %cid = entity-%cid %key = entity-%key %is_draft = entity-%is_draft
                        %fail-cause = if_abap_behv=>cause-unauthorized ) TO failed-process.
        APPEND VALUE #( %cid = entity-%cid %key = entity-%key %is_draft = entity-%is_draft
                        %element-processid = if_abap_behv=>mk-on
                        %msg = new_message_with_text( text = zcl_aib_agent_admin=>not_allowed( entity-processid ) ) )
          TO reported-process.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

  METHOD validate_process.
    READ ENTITIES OF zr_aib_processtp IN LOCAL MODE
      ENTITY process ALL FIELDS WITH CORRESPONDING #( keys ) RESULT DATA(rows).
    LOOP AT rows INTO DATA(row).
      APPEND VALUE #( %tky = row-%tky %state_area = 'CHECK' ) TO reported-process.
      DATA(message) = zcl_aib_agent_admin=>check_process( VALUE #(
        access_id             = row-processid
        model_alias           = row-modelalias
        max_steps             = row-maxsteps
        max_tokens            = row-maxtokens ) ).
      IF message IS NOT INITIAL.
        APPEND VALUE #( %tky = row-%tky ) TO failed-process.
        APPEND VALUE #( %tky        = row-%tky
                        %state_area = 'CHECK'
                        %msg        = new_message_with_text( text = message ) ) TO reported-process.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.
ENDCLASS.
