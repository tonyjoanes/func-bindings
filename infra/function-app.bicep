@description('Base name for the function app and its supporting resources.')
param baseName string

@description('Azure region.')
param location string

@description('App Configuration store endpoint — set directly, not via a reference, because it is needed to resolve all other references.')
param appConfigEndpoint string

@description('App Configuration store name — used to scope the Data Reader role assignment.')
param appConfigStoreName string

@description('Service Bus namespace name — used to scope the Data Receiver role assignment.')
param serviceBusNamespaceName string

// ── Storage account (required by the Functions host) ──────────────────────────
resource storageAccount 'Microsoft.Storage/storageAccounts@2023-05-01' = {
  name: '${replace(baseName, '-', '')}sa'
  location: location
  kind: 'StorageV2'
  sku: {
    name: 'Standard_LRS'
  }
  properties: {
    allowBlobPublicAccess: false
    minimumTlsVersion: 'TLS1_2'
  }
}

// ── Consumption plan ───────────────────────────────────────────────────────────
resource plan 'Microsoft.Web/serverfarms@2023-12-01' = {
  name: '${baseName}-plan'
  location: location
  sku: {
    name: 'Y1'
    tier: 'Dynamic'
  }
}

// ── Function app ───────────────────────────────────────────────────────────────
resource functionApp 'Microsoft.Web/sites@2023-12-01' = {
  name: '${baseName}-func'
  location: location
  kind: 'functionapp'
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    serverFarmId: plan.id
    httpsOnly: true
    siteConfig: {
      netFrameworkVersion: 'v8.0'
      appSettings: [
        // ── Required host settings — must be direct values ─────────────────────
        // These cannot come from App Config because the Functions host needs them
        // before the Azure platform resolves any @Microsoft.AppConfiguration references.
        {
          name: 'FUNCTIONS_WORKER_RUNTIME'
          value: 'dotnet-isolated'
        }
        {
          name: 'FUNCTIONS_EXTENSION_VERSION'
          value: '~4'
        }
        // Managed identity connection to storage — no connection string secret needed.
        // The host uses this account for internal operations (checkpoints, distributed locks).
        {
          name: 'AzureWebJobsStorage__accountName'
          value: storageAccount.name
        }

        // ── Bootstrap setting — set directly ──────────────────────────────────
        // Tells the platform where to find all the @Microsoft.AppConfiguration references below.
        // This is the single "chicken-and-egg" setting; everything else can live in App Config.
        {
          name: 'AppConfig:Endpoint'
          value: appConfigEndpoint
        }

        // ── Trigger binding settings via App Configuration references ──────────
        //
        // HOW THIS WORKS:
        //   The Azure App Service platform resolves @Microsoft.AppConfiguration(...) values
        //   *before* the Functions host process reads the app settings. The host therefore
        //   sees plain strings (e.g. "my-queue") — not reference syntax. This is what closes
        //   the loop: triggers are bound using real values from App Config without any secrets
        //   or queue names having to live directly in app settings or environment variables.
        //
        //   Bicep is the right place to define these references — it makes the pattern
        //   reviewable in code rather than being invisible portal configuration.

        // Service Bus trigger: queue name
        {
          name: 'ServiceBus:QueueName'
          value: '@Microsoft.AppConfiguration(Endpoint=${appConfigEndpoint};Key=FuncBindings:ServiceBus:QueueName)'
        }
        // Service Bus trigger: managed identity FQDN (not a secret).
        // The Functions host looks for {Connection}__fullyQualifiedNamespace for managed identity auth.
        {
          name: 'ServiceBusConnection__fullyQualifiedNamespace'
          value: '@Microsoft.AppConfiguration(Endpoint=${appConfigEndpoint};Key=FuncBindings:ServiceBus:Namespace)'
        }
        // Storage Queue trigger: queue name (connection defaults to AzureWebJobsStorage)
        {
          name: 'Storage:QueueName'
          value: '@Microsoft.AppConfiguration(Endpoint=${appConfigEndpoint};Key=FuncBindings:Storage:QueueName)'
        }
      ]
    }
  }
}

// ── Role assignments ───────────────────────────────────────────────────────────

var appConfigDataReaderRoleId    = '516239f1-63e1-4d78-a4de-a74fb236a071'
var storageBlobDataOwnerRoleId   = 'b7e6dc6d-f1e8-4753-8033-0f276bb0955b'
var storageQueueContributorRoleId = '974c5e8b-45b9-4653-ba55-5f855dd0fb88'
var storageTableContributorRoleId = '0a9a7e1f-b9d0-4cc4-a60d-0319b160aaa3'

// Existing App Config store reference (in the same resource group)
resource appConfigStore 'Microsoft.AppConfiguration/configurationStores@2023-03-01' existing = {
  name: appConfigStoreName
}

// Function app → App Config Data Reader
// Required for both @Microsoft.AppConfiguration reference resolution (platform-level)
// and the AddAzureAppConfiguration SDK call in Program.cs (worker-level).
resource appConfigReaderRole 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(functionApp.id, appConfigStore.id, appConfigDataReaderRoleId)
  scope: appConfigStore
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', appConfigDataReaderRoleId)
    principalId: functionApp.identity.principalId
    principalType: 'ServicePrincipal'
  }
}

// Function app → Storage Blob Data Owner (required for AzureWebJobsStorage managed identity)
resource storageBlobOwnerRole 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(functionApp.id, storageAccount.id, storageBlobDataOwnerRoleId)
  scope: storageAccount
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', storageBlobDataOwnerRoleId)
    principalId: functionApp.identity.principalId
    principalType: 'ServicePrincipal'
  }
}

// Function app → Storage Queue Data Contributor
resource storageQueueRole 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(functionApp.id, storageAccount.id, storageQueueContributorRoleId)
  scope: storageAccount
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', storageQueueContributorRoleId)
    principalId: functionApp.identity.principalId
    principalType: 'ServicePrincipal'
  }
}

// Function app → Storage Table Data Contributor (used by Functions host internally)
resource storageTableRole 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(functionApp.id, storageAccount.id, storageTableContributorRoleId)
  scope: storageAccount
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', storageTableContributorRoleId)
    principalId: functionApp.identity.principalId
    principalType: 'ServicePrincipal'
  }
}

output functionAppName string = functionApp.name
output principalId string = functionApp.identity.principalId
