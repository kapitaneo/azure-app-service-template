targetScope = 'resourceGroup'

@sealed()
type PrivateNetwork = {
  @minLength(1)
  integrationSubnetId: string
  @minLength(1)
  privateEndpointSubnetId: string
  @minLength(1)
  privateDnsZoneId: string
}

@minLength(3)
@maxLength(20)
@description('Prefix using lowercase letters and digits, starting with a letter.')
param appNamePrefix string

@allowed([
  'dev'
  'prod'
])
param environmentName string

@allowed([
  'F1'
  'B1'
])
param appServiceSku string = 'B1'

param location string = resourceGroup().location
param existingAppServicePlanId string = ''
param privateNetwork PrivateNetwork?

param enableStorage bool = true
param enableMonitoring bool = true
param enableKeyVault bool = true

@minLength(1)
@maxLength(127)
param keyVaultSecretName string = 'demo-message'

var suffix = uniqueString(resourceGroup().id, appNamePrefix, environmentName)
var appName = '${appNamePrefix}-${environmentName}-${suffix}'
var tags = {
  application: appNamePrefix
  environment: environmentName
}

module appService 'modules/app-service.bicep' = {
  name: 'app-${deployment().name}'
  params: {
    appName: appName
    location: location
    appServiceSku: appServiceSku
    existingAppServicePlanId: existingAppServicePlanId
    integrationSubnetId: privateNetwork.?integrationSubnetId ?? ''
    tags: tags
  }
}

module privateEndpoint 'modules/private-endpoint.bicep' = if (privateNetwork != null) {
  name: 'endpoint-${deployment().name}'
  params: {
    appName: appName
    appId: appService.outputs.appId
    location: location
    subnetId: privateNetwork!.privateEndpointSubnetId
    privateDnsZoneId: privateNetwork!.privateDnsZoneId
    tags: tags
  }
}

module storage 'modules/storage-account.bicep' = if (enableStorage) {
  name: 'storage-${deployment().name}'
  params: {
    accountName: 'st${suffix}'
    location: location
    appPrincipalId: appService.outputs.principalId
    tags: tags
  }
}

module keyVault 'modules/key-vault.bicep' = if (enableKeyVault) {
  name: 'vault-${deployment().name}'
  params: {
    vaultName: 'kv-${suffix}'
    location: location
    appPrincipalId: appService.outputs.principalId
    tags: tags
  }
}

module monitoring 'modules/monitoring.bicep' = if (enableMonitoring) {
  name: 'monitoring-${deployment().name}'
  params: {
    appName: appName
    location: location
    tags: tags
  }
}

resource webApp 'Microsoft.Web/sites@2024-11-01' existing = {
  name: appName
}

resource appSettings 'Microsoft.Web/sites/config@2024-11-01' = {
  parent: webApp
  name: 'appsettings'
  properties: union({
    SCM_DO_BUILD_DURING_DEPLOYMENT: 'false'
  }, enableStorage ? {
    Storage__BlobServiceUri: storage!.outputs.blobServiceUri
    Storage__ContainerName: storage!.outputs.containerName
  } : {}, enableMonitoring ? {
    // The expression runs only when the monitoring module is deployed.
    #disable-next-line BCP318
    APPLICATIONINSIGHTS_CONNECTION_STRING: monitoring.outputs.appInsightsConnectionString
    ApplicationInsightsAgent_EXTENSION_VERSION: '~3'
    XDT_MicrosoftApplicationInsights_Mode: 'recommended'
    XDT_MicrosoftApplicationInsights_PreemptSdk: '1'
  } : {}, enableKeyVault ? {
    Demo__Secret: '@Microsoft.KeyVault(VaultName=${keyVault!.outputs.vaultName};SecretName=${keyVaultSecretName})'
  } : {})
  dependsOn: [
    // Keep the app dependency when the optional modules are disabled.
    #disable-next-line no-unnecessary-dependson
    appService
  ]
}

output appName string = appName
output appUrl string = appService.outputs.appUrl
output keyVaultName string = enableKeyVault ? keyVault!.outputs.vaultName : ''
