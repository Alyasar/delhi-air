// The Delhi Air app. Run shared.bicep first.
param location string = resourceGroup().location
param registryName string = 'alyasaraiprojects'
param imageTag string = 'v1'

@secure()
param openaqKey string

resource registry 'Microsoft.ContainerRegistry/registries@2023-07-01' existing = {
  name: registryName
}

resource environment 'Microsoft.App/managedEnvironments@2024-03-01' existing = {
  name: 'cae-ai-projects'
}

resource identity 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' existing = {
  name: 'id-ai-projects'
}

resource app 'Microsoft.App/containerApps@2024-03-01' = {
  name: 'delhi-air'
  location: location
  identity: {
    type: 'UserAssigned'
    userAssignedIdentities: { '${identity.id}': {} }
  }
  properties: {
    environmentId: environment.id
    workloadProfileName: 'Consumption'
    configuration: {
      ingress: { external: true, targetPort: 8000, allowInsecure: false }
      registries: [
        { server: registry.properties.loginServer, identity: identity.id }
      ]
      secrets: [
        { name: 'openaq-api-key', value: openaqKey }
      ]
    }
    template: {
      containers: [
        {
          name: 'delhi-air'
          image: '${registry.properties.loginServer}/delhi-air:${imageTag}'
          resources: { cpu: json('0.5'), memory: '1Gi' }
          env: [
            { name: 'OPENAQ_API_KEY', secretRef: 'openaq-api-key' }
          ]
          probes: [
            { type: 'Startup', httpGet: { path: '/health', port: 8000 }, periodSeconds: 5, failureThreshold: 24 }
            { type: 'Liveness', httpGet: { path: '/health', port: 8000 }, periodSeconds: 30 }
          ]
        }
      ]
      scale: { minReplicas: 0, maxReplicas: 1 } // Sleeps when nobody visits, so it costs almost nothing
    }
  }
}

output url string = 'https://${app.properties.configuration.ingress.fqdn}'
