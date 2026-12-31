@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'AI Bridge: Sign-In'
@Metadata.ignorePropagatedAnnotations: true
@ObjectModel.resultSet.sizeCategory: #XS
define view entity ZI_AIB_AuthModeVH
  as select from I_Language
{
      @EndUserText.label: 'Sign-In'
      @ObjectModel.text.element: ['AuthModeName']
  key cast( 'K' as abap.char( 1 ) ) as AuthMode,
      @EndUserText.label: 'Meaning'
      cast( 'API key of this connection' as abap.char( 40 ) ) as AuthModeName
}
where
  Language = 'E'
union all select from I_Language
{
  key cast( 'D' as abap.char( 1 ) ) as AuthMode,
      cast( 'The destination signs in' as abap.char( 40 ) ) as AuthModeName
}
where
  Language = 'E'
