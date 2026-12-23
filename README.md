# Azure App Service CI/CD starter

An ASP.NET Core .NET 10 sample with an Azure DevOps build pipeline, a shared deployment stage, and Bicep infrastructure. The build publishes one release artifact. The deployment stage consumes it, applies Bicep, uploads the ZIP, and checks the running app.

| File | Purpose |
| --- | --- |
| `azure-pipelines.yml` | Builds the app, checks it locally, compiles Bicep, and publishes the release artifact. |
| `pipelines/deploy-stage.yml` | Loads an environment's variable group and deploys infrastructure and app in separate Azure DevOps tasks. |
| `infra/main.bicep` | Composes the Linux App Service and its plan, a Blob Storage container, a Key Vault, and telemetry. |
| `infra/modules/monitoring.bicep` | Creates Application Insights and its Log Analytics workspace. |
| `infra/modules/private-endpoint.bicep` | Connects the web app to an existing private network when enabled. |

## Run the pipeline

1. Copy the files into a repository with a `main` branch and create an Azure DevOps Services pipeline from `azure-pipelines.yml`. The initial run builds only. For pull request validation on Azure Repos, configure a **Build validation** branch policy. [Azure Pipelines triggers](https://learn.microsoft.com/en-us/azure/devops/pipelines/troubleshooting/troubleshoot-triggers?view=azure-devops)
2. For development deployment, create a resource group, an Azure DevOps environment named `starter-dev`, and a workload identity federation service connection named `starter-dev-azure`. Authorize the pipeline to use them. Give the connection **Contributor** on the resource group and permission scoped to that group to assign **Storage Blob Data Contributor** and **Key Vault Secrets User** to the app identity. You can delegate the role assignments with conditions that restrict those roles. For a public repository, protect `main` and add a **Branch control** check on the service connection. [Workload identity federation](https://learn.microsoft.com/en-us/azure/devops/pipelines/release/configure-workload-identity?view=azure-devops) · [Delegate role assignment management](https://learn.microsoft.com/en-us/azure/role-based-access-control/delegate-role-assignments-portal) · [Approvals and checks](https://learn.microsoft.com/en-us/azure/devops/pipelines/process/approvals?view=azure-devops)
3. In **Pipelines → Library**, create and authorize `starter-dev-settings` with the variables below. Run the pipeline from `main` with **Deploy to development** selected.

| Library variable | Example | Purpose |
| --- | --- | --- |
| `resourceGroupName` | `rg-starter-dev` | The target Azure resource group. |
| `location` | `eastus` | The Azure region for the infrastructure. |
| `appNamePrefix` | `webstarter` | A stable prefix of 3–20 lowercase letters or digits, starting with a letter. |

The development and optional production stages use identical variable names. For production, repeat the setup with `starter-prod-settings`, `starter-prod`, and `starter-prod-azure`. Add an approval on the production environment and run with both deployment switches enabled. Production uses the same artifact after development succeeds.

## Configure optional infrastructure

The default run uses a new Linux App Service plan, Blob Storage, Key Vault, and telemetry. To change the infrastructure for an environment, add an ARM parameters file under `infra/parameters/` and set `armParametersFile` to its filename in that environment's deployment stage. The ARM task reads the file directly. The variable group still supplies the resource group, location, and app name prefix. Use `existingAppServicePlanId` to reuse a compatible Linux plan in the same region and subscription. Set `enableStorage`, `enableKeyVault`, or `enableMonitoring` to `false` to omit that module from a deployment. Incremental deployments preserve previously created resources. [ARM parameter files](https://learn.microsoft.com/en-us/azure/azure-resource-manager/templates/parameter-files)

For private App Service, copy `infra/parameters/private.example.parameters.json` and replace the placeholders with your resource IDs. Use a supported paid plan, a subnet delegated to `Microsoft.Web/serverFarms`, a separate private endpoint subnet, and the `privatelink.azurewebsites.net` zone. Give the deployment identity access to attach these resources. Set both stage parameters as shown. The Linux agent pool must reach the app and its SCM endpoint using private DNS. [App Service Private Endpoint](https://learn.microsoft.com/en-us/azure/app-service/networking/private-endpoint) · [VNet integration](https://learn.microsoft.com/en-us/azure/app-service/configure-vnet-integration-enable)

```yaml
armParametersFile: private-prod.parameters.json
deploymentPool: private-linux-agents
```

## Try the resources

- **Key Vault.** The app identity receives permission to read secrets. Create `demo-message` in the deployed vault with an operator account that can write secrets. The deployment's `keyVaultName` output identifies the vault. After the role propagates, refresh the app's Key Vault references or restart the app. `/health/config` returns HTTP 204 when the sample reads the value. You can set `requireKeyVaultSecret: true` for subsequent deployments to check that endpoint. [Key Vault references](https://learn.microsoft.com/en-us/azure/app-service/app-service-key-vault-references)
- **Blob Storage.** Bicep sets `Storage:BlobServiceUri` and `Storage:ContainerName` and grants the app identity access to that container. An application can use those settings with the Azure Blob SDK and a managed identity credential. [Authorize Blob access with Microsoft Entra ID](https://learn.microsoft.com/en-us/azure/storage/common/storage-auth-aad-msi)
- **Telemetry.** Bicep connects App Service to workspace-based Application Insights and enables codeless ASP.NET Core instrumentation. The Log Analytics workspace keeps logs for 30 days by default. [App Service autoinstrumentation](https://learn.microsoft.com/en-us/azure/azure-monitor/app/azure-web-apps-net-core?tabs=linux)

The App Service plan defaults to paid `B1`. Use a dedicated resource group for a disposable demo so its resources can be cleaned up together.
