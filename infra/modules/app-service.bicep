param appName string
param location string
param appServiceSku string
param existingAppServicePlanId string
param integrationSubnetId string
param tags object

resource plan 'Microsoft.Web/serverfarms@2024-11-01' = if (empty(existingAppServicePlanId)) {
  name: 'plan-${appName}'
  location: location
  kind: 'linux'
  tags: tags
  sku: {
    name: appServiceSku
    capacity: 1
  }
  properties: {
    reserved: true
  }
}

resource app 'Microsoft.Web/sites@2024-11-01' = {
  name: appName
  location: location
  kind: 'app,linux'
  tags: tags
  identity: {
    type: 'SystemAssigned'
  }
  properties: union({
    serverFarmId: empty(existingAppServicePlanId) ? plan!.id : existingAppServicePlanId
    httpsOnly: true
    publicNetworkAccess: empty(integrationSubnetId) ? 'Enabled' : 'Disabled'
    clientAffinityEnabled: false
    siteConfig: {
      linuxFxVersion: 'DOTNETCORE|10.0'
      alwaysOn: appServiceSku != 'F1'
      ftpsState: 'Disabled'
      minTlsVersion: '1.2'
      scmMinTlsVersion: '1.2'
    }
  }, empty(integrationSubnetId) ? {} : {
    virtualNetworkSubnetId: integrationSubnetId
  })
}

resource scmPolicy 'Microsoft.Web/sites/basicPublishingCredentialsPolicies@2024-11-01' = {
  parent: app
  name: 'scm'
  properties: {
    allow: false
  }
}

resource ftpPolicy 'Microsoft.Web/sites/basicPublishingCredentialsPolicies@2024-11-01' = {
  parent: app
  name: 'ftp'
  properties: {
    allow: false
  }
}

output appId string = app.id
output principalId string = app.identity.principalId
output appUrl string = 'https://${app.properties.defaultHostName}'
