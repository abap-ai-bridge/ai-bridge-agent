CLASS ltcl_store DEFINITION FOR TESTING RISK LEVEL HARMLESS DURATION SHORT FINAL.
  PRIVATE SECTION.
    CLASS-DATA environment TYPE REF TO if_osql_test_environment.
    DATA cut TYPE REF TO zif_aib_agent_store.
    CLASS-METHODS class_setup.
    CLASS-METHODS class_teardown.
    METHODS setup.
    METHODS fails RETURNING VALUE(result) TYPE abap_bool.
    METHODS reads_all_levels FOR TESTING RAISING cx_static_check.
    METHODS no_process FOR TESTING.
    METHODS no_model FOR TESTING.
    METHODS connection_not_released FOR TESTING.
    METHODS writes_log FOR TESTING RAISING cx_static_check.
ENDCLASS.
CLASS ltcl_store IMPLEMENTATION.
  METHOD class_setup.
    environment = cl_osql_test_environment=>create( i_dependency_list = VALUE #(
      ( 'ZAIB_PROCESS' ) ( 'ZAIB_LLM_MODEL' ) ( 'ZAIB_LLM_CONN' ) ( 'ZAIB_LLM_RUN' ) ) ).
  ENDMETHOD.
  METHOD class_teardown.
    environment->destroy( ).
  ENDMETHOD.
  METHOD setup.
    environment->clear_doubles( ).
    INSERT zaib_process FROM @( VALUE #( access_id = 'P1' model_alias = 'STANDARD' max_steps = 3 ) ).
    INSERT zaib_llm_model FROM @( VALUE #( model_alias = 'STANDARD' conn_id = 'C1' model_id = 'm' ) ).
    INSERT zaib_llm_conn FROM @( VALUE #( conn_id = 'C1' status = 'R' api_format = 'A' ) ).
    cut = NEW zcl_aib_agent_store( ).
  ENDMETHOD.
  METHOD fails.
    TRY.
        cut->read_config( 'P1' ).
      CATCH zcx_aib_llm.
        result = abap_true.
    ENDTRY.
  ENDMETHOD.
  METHOD reads_all_levels.
    DATA(config) = cut->read_config( 'P1' ).
    cl_abap_unit_assert=>assert_equals( act = config-process-max_steps exp = 3 ).
    cl_abap_unit_assert=>assert_equals( act = config-model-model_id exp = 'm' ).
    cl_abap_unit_assert=>assert_equals( act = config-connection-api_format exp = 'A' ).
  ENDMETHOD.
  METHOD no_process.
    DELETE FROM zaib_process WHERE access_id = 'P1'.
    cl_abap_unit_assert=>assert_true( fails( ) ).
  ENDMETHOD.
  METHOD no_model.
    DELETE FROM zaib_llm_model WHERE model_alias = 'STANDARD'.
    cl_abap_unit_assert=>assert_true( fails( ) ).
  ENDMETHOD.
  METHOD connection_not_released.
    UPDATE zaib_llm_conn SET status = 'D' WHERE conn_id = 'C1'.
    cl_abap_unit_assert=>assert_true( fails( ) ).
  ENDMETHOD.
  METHOD writes_log.
    DATA(entry) = VALUE zaib_llm_run( call_id = cl_system_uuid=>create_uuid_x16_static( ) run_id = 'R' step_no = 1 ).
    cut->start_call( entry ).
    entry-outcome = 'S'.
    entry-output_tokens = 7.
    cut->finish_call( entry ).
    SELECT SINGLE * FROM zaib_llm_run WHERE run_id = 'R' INTO @DATA(row).
    cl_abap_unit_assert=>assert_equals( act = row-outcome exp = 'S' ).
    cl_abap_unit_assert=>assert_equals( act = row-output_tokens exp = 7 ).
    cl_abap_unit_assert=>assert_not_initial( row-ts_start ).
    cl_abap_unit_assert=>assert_not_initial( row-ts_end ).
  ENDMETHOD.
ENDCLASS.
