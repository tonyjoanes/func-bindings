targetScope = 'resourceGroup'

@description('Base name used to prefix all resource names. Must be globally unique for some resources.')
param baseName string = 'funcbindings'

@description('Azure region for all resources.')
param location string = resourceGroup().location

@description('Name of the Service Bus queue the function will listen on.')
param serviceBusQueueName string = 'my-service-bus-queue'

@description('Name of the Storage queue the function will listen on.')
param storageQueueName string = 'my-storage-queue'

@description('Optional label applied to App Config key-values (useful to separate dev/staging/prod values).')
param appConfigLabel string = ''

// ── Service Bus namespace + queue ─────────────────────────────────────────────
module serviceBus 'service-bus.bicep' = {
  name: 'serviceBus'
  params: {
    namespaceName: '${baseName}-sb'
    location: location
    queueName: serviceBusQueueName
  }
}

// ── App Configuration store seeded with key-values ────────────────────────────
// The actual values (queue names, Service Bus FQDN) live here.
// Function app settings reference these keys via @Microsoft.AppConfiguration(...).
module appConfig 'app-config.bicep' = {
  name: 'appConfig'
  params: {
    storeName: '${baseName}-appconfig'
    location: location
    serviceBusQueueName: serviceBusQueueName
    serviceBusNamespace: serviceBus.outputs.fullyQualifiedNamespace
    storageQueueName: storageQueueName
    label: appConfigLabel
  }
}

// ── Function app + supporting resources ───────────────────────────────────────
module functionApp 'function-app.bicep' = {
  name: 'functionApp'
  params: {
    baseName: baseName
    location: location
    appConfigEndpoint: appConfig.outputs.endpoint
    appConfigStoreName: appConfig.outputs.storeName
    serviceBusNamespaceName: serviceBus.outputs.namespaceName
  }
}

// ── Post-deploy: grant function app identity access to Service Bus ─────────────
// Placed in main.bicep so we have both the principal ID (from functionApp) and the
// namespace resource (from serviceBus) without creating circular module dependencies.
module serviceBusRoleAssignment 'service-bus-role.bicep' = {
  name: 'serviceBusRoleAssignment'
  params: {
    serviceBusNamespaceName: serviceBus.outputs.namespaceName
    principalId: functionApp.outputs.principalId
  }
}

output functionAppName string = functionApp.outputs.functionAppName
output appConfigEndpoint string = appConfig.outputs.endpoint
