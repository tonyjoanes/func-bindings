using './main.bicep'

// Adjust these per environment. baseName must be globally unique for some Azure resources
// (App Config store name, function app hostname).
param baseName = 'funcbindings-demo'
param location = 'uksouth'
param serviceBusQueueName = 'my-service-bus-queue'
param storageQueueName = 'my-storage-queue'

// Optional: use a label to have separate App Config values per environment
// while sharing a single store. Leave empty to use unlabelled key-values.
param appConfigLabel = ''
