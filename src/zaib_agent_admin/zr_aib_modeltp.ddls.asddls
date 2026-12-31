@AccessControl.authorizationCheck: #CHECK
@EndUserText.label: 'AI Bridge: Model'
@Metadata.ignorePropagatedAnnotations: true
define root view entity ZR_AIB_ModelTP
  as select from zaib_llm_model
{
  key model_alias           as ModelAlias,
      conn_id               as ConnectionId,
      model_id              as ModelId,
      max_output            as MaxOutput,
      effort                as Effort,
      description           as Description,
      @Semantics.user.lastChangedBy: true
      last_changed_by       as LastChangedBy,
      @Semantics.systemDateTime.lastChangedAt: true
      last_changed_at       as LastChangedAt,
      @Semantics.systemDateTime.localInstanceLastChangedAt: true
      local_last_changed_at as LocalLastChangedAt
}
