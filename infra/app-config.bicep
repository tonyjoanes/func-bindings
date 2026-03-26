@description('Name of the App Configuration store.')
param storeName string

@description('Azure region.')
param location string

@description('Service Bus queue name to seed into App Config.')
param serviceBusQueueName string

@description('Service Bus namespace FQDN (e.g. myns.servicebus.windows.net).')
param serviceBusNamespace string

@description('Storage queue name to seed into App Config.')
param storageQueueName string

@description('Optional label for key-values (useful to separate dev/staging/prod).')
param label string = ''

resource store 'Microsoft.AppConfiguration/configurationStores@2023-03-01' = {
  name: storeName
  location: location
  sku: {
    name: 'standard'
  }
  properties: {
    disableLocalAuth: true // enforce managed identity access; no access keys
  }
}

// ── Key-values seeded by Bicep ─────────────────────────────────────────────────
// These are the real values that function app settings will reference at runtime
// via the @Microsoft.AppConfiguration(...) syntax deployed in function-app.bicep.
//
// The key name format encodes the label: "key\label" (backslash separator, no label = no suffix).
// Using a label lets you have separate values per environment without separate App Config stores.

var labelSuffix = empty(label) ? '' : '\\${label}'

resource kvServiceBusQueueName 'Microsoft.AppConfiguration/configurationStores/keyValues@2023-03-01' = {
  parent: store
  name: 'FuncBindings:ServiceBus:QueueName${labelSuffix}'
  properties: {
    value: serviceBusQueueName
  }
}

resource kvServiceBusNamespace 'Microsoft.AppConfiguration/configurationStores/keyValues@2023-03-01' = {
  parent: store
  name: 'FuncBindings:ServiceBus:Namespace${labelSuffix}'
  properties: {
    value: serviceBusNamespace
  }
}

resource kvStorageQueueName 'Microsoft.AppConfiguration/configurationStores/keyValues@2023-03-01' = {
  parent: store
  name: 'FuncBindings:Storage:QueueName${labelSuffix}'
  properties: {
    value: storageQueueName
  }
}

// Example: a runtime config value loaded by Program.cs via AddAzureAppConfiguration.
// This is not used for trigger binding — it is consumed via IConfiguration in function code.
resource kvProcessingMode 'Microsoft.AppConfiguration/configurationStores/keyValues@2023-03-01' = {
  parent: store
  name: 'FuncBindings:ProcessingMode${labelSuffix}'
  properties: {
    value: 'azure'
  }
}

output endpoint string = store.properties.endpoint
output storeName string = store.name
output storeId string = store.id
