@AccessControl.authorizationCheck: #CHECK
@EndUserText.label: 'AI Bridge: Process Settings'
@Metadata.ignorePropagatedAnnotations: true
define root view entity ZR_AIB_ProcessTP
  as select from zaib_process
  association [0..1] to ZI_AIB_ProcessVH as _Process on $projection.ProcessId = _Process.ProcessId
{
  key access_id             as ProcessId,
      model_alias           as ModelAlias,
      max_steps             as MaxSteps,
      max_tokens            as MaxTokens,
      @Semantics.user.lastChangedBy: true
      last_changed_by       as LastChangedBy,
      @Semantics.systemDateTime.lastChangedAt: true
      last_changed_at       as LastChangedAt,
      @Semantics.systemDateTime.localInstanceLastChangedAt: true
      local_last_changed_at as LocalLastChangedAt,
      _Process
}
