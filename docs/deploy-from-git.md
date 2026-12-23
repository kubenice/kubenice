# Deploying an application from Git

English · [Tiếng Việt](vi/deploy-from-git.md)

This page is for developers who have a repository and want it to run in a project, and for the administrator who connects KubeNice to their Git server. KubeNice reads the repository, finds out how it is packaged and deploys it as a **Git app**. After that it deploys every new commit of the branch you chose, or every new tag, and goes back to the previous version when a new one is not healthy.

| Action | Permission |
|---|---|
| Connect GitHub, save credentials for all projects | `app-credentials:manage` |
| See Git apps and their history | `apps:read` |
| Deploy now, cancel, go back to an earlier version | `apps:operate` |
| Create, change and delete Git apps, create a deploy hook | `apps:manage` |

To start, open the page that deploys an application, choose **From a Git repository**, pick the repository and press **Deploy**. The page first shows what will be deployed, which values are missing and what is not carried over.

## Connect GitHub

An administrator does this once, in **Administration → Credentials**. KubeNice creates a GitHub App on a personal account, an organization or a GitHub Enterprise Server. You confirm it on GitHub and choose the repositories it is installed on. There is no token or key to copy. Finish within one hour, or start again.

The App asks for:

- read access to code, metadata and workflow runs
- write access to commit statuses, to show the result of a deployment on the commit

Every project can use every connection, so install the App only on repositories that people who deploy may read.

**With a public address**, GitHub tells KubeNice about a push and KubeNice checks the repository at once. Set `--external-url` or `KUBENICE_EXTERNAL_URL` (see [configuration.md](configuration.md)) to an address that starts with `https://` and that GitHub can reach. Do this before you connect. If the address is set or changed later, delete the connection and connect GitHub again.

**Without one**, everything else works the same. KubeNice checks each repository every minute, and needs no connection from the internet.

A connection that a Git app uses cannot be deleted.

## Use another Git server

Any HTTPS or SSH repository URL works. For a private repository, save a Git credential first: an access token, a username and password, or an SSH key. It can belong to one project, or to all of them under **Administration → Credentials → Git credentials**.

A Git server inside your cluster or network works too. It needs `https://` or SSH; plain `http://` is refused. If its certificate is self-signed, add the certificate of its CA to the credential.

KubeNice checks these repositories every minute too. It does not wait for their CI and does not report on the commit; both need a GitHub connection.

### Deploy hook

A deploy hook is a secret URL that makes KubeNice check the repository and the followed images at once. Create it in the settings of the Git app and copy it, because it is shown only once. Creating a new one turns the old one off. Your Git server or CI must be able to reach KubeNice.

KubeNice ignores the content of the request, so a hook cannot choose what is deployed. Two checks of the same Git app start at least 10 seconds apart.

In GitLab, save the URL as a masked CI/CD variable and call it after the job that pushes the image:

```yaml
deploy:
  stage: deploy
  image:
    name: curlimages/curl
    entrypoint: [""]
  script:
    - curl --fail --request POST "$KUBENICE_DEPLOY_HOOK"
  rules:
    - if: $CI_COMMIT_BRANCH == $CI_DEFAULT_BRANCH
```

You can also add the URL as a webhook for push events in the settings of the project.

In Gitea, open the settings of the repository, add a webhook of the type Gitea, paste the URL as the target and choose push events with the method `POST`.

## What KubeNice looks for

KubeNice lists everything it can deploy, best first, and you can choose another entry. It looks up to six directories below the root. It skips directories whose name starts with a dot, and `node_modules`, `vendor`, `testdata`, `dist`, `build` and `target`.

Files with a word such as `dev`, `test`, `local`, `override` or `example` in their path come after the other Compose files.

### Compose

KubeNice looks for `compose*.yaml`, `docker-compose*.yml` and other YAML files with `services`. Each service becomes an application with the name it has in the file, so the services reach each other as before. Every service needs an `image`.

```yaml
services:
  web:
    image: ghcr.io/acme/web:main
    ports:
      - "8080:8080"
    environment:
      DATABASE_URL: postgres://app:${DB_PASSWORD:?password of the database}@db:5432/app
    depends_on:
      migrate:
        condition: service_completed_successfully

  migrate:
    image: ghcr.io/acme/web:main
    command: ["./migrate"]
    restart: "no"
    environment:
      DATABASE_URL: postgres://app:${DB_PASSWORD:?password of the database}@db:5432/app
    depends_on:
      db:
        condition: service_healthy

  db:
    image: postgres:18
    environment:
      POSTGRES_USER: app
      POSTGRES_PASSWORD: ${DB_PASSWORD:?password of the database}
    healthcheck:
      test: ["CMD", "pg_isready", "-U", "app"]
    volumes:
      - db-data:/var/lib/postgresql

volumes:
  db-data:
```

- A named volume becomes a persistent volume of 10 GiB. You can change the size and storage class.
- A file such as `./nginx.conf:/etc/nginx/nginx.conf` is mounted with the content of the deployed commit. So is a directory with at most 20 files and no subdirectories. One service can have 512 KiB of such files.
- A relative directory that is not in the repository, such as `./data`, becomes a persistent volume.
- A service with `profiles` is left out unless you choose its profile.

Two Git apps in one project cannot both have a service `db`. Use another project for one of them.

`depends_on` sets the order of a deployment. It is also what the project's **Map** tab shows as "needs".

### Swarm stack

A YAML file with `stack` in its name is read like a Compose file. Files under `secrets:` appear in `/run/secrets/`, and `configs:` at the path the file states. KubeNice asks you for the content of those that are `external`.

With `update_config.order`, `start-first` starts the new version before it stops the old one and `stop-first` does the opposite. A Traefik label with `Host(...)` is proposed as the domain. Changing the label later does not change the domain.

### Kustomize

KubeNice looks for directories with a `kustomization.yaml`. An overlay that no other directory uses comes first, and among those one with `prod` or `production` in its path. All resources and bases must be files of the same repository. Remote ones are refused, and so are `helmCharts` entries.

### Kubernetes YAML

KubeNice looks for directories with YAML files that have `apiVersion` and `kind`. It deploys the files directly in the directory you choose, without its subdirectories, up to 1 MiB in total.

The rules for pasted YAML apply here and to Kustomize and charts. Cluster-wide objects, RBAC, DaemonSets, bare Pods and CRDs are refused.

### Helm chart

KubeNice looks for a `Chart.yaml`. You can add values files from the repository; a later one wins over an earlier one. Dependencies must be committed under `charts/`, because KubeNice does not download them.

## Values and secrets

KubeNice asks for what a Compose file needs and the repository does not hold:

- `${NAME:?hint}` is required, and the hint is shown next to the field
- `${NAME}` is asked for, and may stay empty
- `${NAME:-default}` is not asked for
- secrets and configs that are `external` or come from the environment are required

A `.env` file next to the Compose file is read, and its variables are not asked for. Do not commit passwords in it.

Values are stored encrypted. A variable counts as a secret when its name contains a word such as `PASSWORD`, `PASS`, `SECRET`, `TOKEN` or `KEY`, or when it is the address of a database, cache or broker, such as `DATABASE_URL`. A secret is never shown again, only whether it is set, and the deployment log shows `***` in its place. Secrets shorter than four characters are not masked.

A changed value takes effect with the next deployment. When a new commit needs a value that is not set, its deployment fails and the running version stays.

These values are for Compose and stack files only. Charts, Kustomize and YAML get theirs from the repository, or from Secrets in the project.

### Secrets of the project in YAML, Kustomize and charts

A workload can use a Secret that the same repository defines. It can also use one that you created in the project, so that the password stays out of Git, but only after you allow it: add its name to the Secrets this repository may use, in the settings of the Git app. Otherwise anyone who can push a commit could read every Secret in the project.

- The deployment of a commit that uses a Secret you have not allowed fails before it changes anything, and the running version stays. This also applies when you go back to an earlier version.
- Optional references count too. `imagePullSecrets` do not.
- To allow a Secret that holds a database password you need the permission `databases:credentials`. You need it again when you point the Git app to another repository.
- You can allow a Secret before it exists. Kubernetes reports it when it is missing.

## Images

### Private registries

Save a registry credential in the project, or for all projects under **Administration → Credentials → Container registries**. KubeNice picks the one whose server matches the image. A credential of the project comes before a shared one.

### Which image a commit gets

In a Compose or stack file, a service can follow its image. This is on from the start when the image is on `ghcr.io` under the owner of the repository, or when its label `org.opencontainers.image.source` names the repository. You can change it per service. For the image `ghcr.io/acme/web:main`, KubeNice then takes the first of these that exists:

1. `ghcr.io/acme/web:<commit>`, with the full commit ID
2. `ghcr.io/acme/web:sha-<7>`, with the first 7 characters of it
3. `ghcr.io/acme/web:main`, the tag in the file

It runs exactly that image, even if the tag moves during the deployment. KubeNice looks at followed images every 2 minutes, and deploys again when one has changed.

An image that is not followed, such as `postgres:18`, stays at the version that runs until the file names another one. A new commit does not restart it.

### Push an image for each commit with GitHub Actions

This workflow pushes the tags `<commit>` and `main` to GHCR. Replace `acme/web`; GHCR accepts only lowercase names.

```yaml
name: image
on:
  push:
    branches: [main]
permissions:
  contents: read
  packages: write
jobs:
  image:
    runs-on: ubuntu-latest
    env:
      IMAGE: ghcr.io/acme/web
    steps:
      - uses: actions/checkout@v7
      - name: Log in to GHCR
        run: echo "${{ secrets.GITHUB_TOKEN }}" | docker login ghcr.io -u "${{ github.actor }}" --password-stdin
      - name: Build and push
        run: |
          docker build \
            --label "org.opencontainers.image.source=https://github.com/${{ github.repository }}" \
            -t "$IMAGE:${{ github.sha }}" -t "$IMAGE:main" .
          docker push "$IMAGE:${{ github.sha }}"
          docker push "$IMAGE:main"
```

If the package is private, save a registry credential for `ghcr.io`.

## Migrations and other one-shot services

A one-shot service runs to its end once per deployment. KubeNice treats a service as one-shot when:

- it has `restart: "no"`, or the stack restart policy `none`
- it has `on-failure` and another service waits for it with `service_completed_successfully`
- it has `on-failure`, no ports and no health check, and a word such as `init`, `migrate`, `setup` or `seed` in its name

A service without a restart policy is kept running, so give your migration `restart: "no"`. You can also change this per service in the settings of the Git app.

When a deployment changes anything, every one-shot service runs again, even if it did not change itself. Write migrations so that a second run does no harm. Services that wait with `service_completed_successfully` are updated only after the run succeeded. If a migration fails before anything else was changed, the deployment fails and the running version stays.

With `restart: "no"` a failed run is not tried again. With `on-failure:3` it is tried again up to three times. A run must end within the time to become ready, 10 minutes by default.

A one-shot service of a stack with `replicas: 0` is left out, because it is meant to be started by hand.

## Waiting for CI

With a GitHub connection, a deployment waits until all workflow runs of its commit have finished.

- If a run fails or is cancelled, the commit is not deployed and the previous version keeps running.
- If no run appears within 2 minutes, the deployment goes on.
- If CI is not finished after 60 minutes, the deployment fails. You can set 5 to 360 minutes, or turn waiting off.

If a newer commit arrives while a deployment waits, it takes its place. A deployment that has begun to change services finishes first.

Without CI to wait for, KubeNice may see the commit before its image exists. It then deploys the image when the tag in the file moves. If that tag does not exist yet either, it tries again until the time to become ready has passed.

## When a version is not healthy

A deployment succeeds when every changed service is ready and stays so for 30 seconds. It fails when:

- a service is not ready within 10 minutes (you can set 1 to 120)
- a container has restarted 5 times
- a pod still cannot start after 2 minutes, for example because its image cannot be pulled

KubeNice then puts all services back to the last version that worked, and shows the reason and the end of the log. It does not try the same commit again by itself. Push a fix, or press **Deploy now**.

When the first deployment fails there is nothing to go back to. It stays in place so that you can look at it.

Add a `healthcheck` to your services. Without a real one, KubeNice notices crashes but not a service that runs and answers with errors.

## Going back yourself

Open **History**, choose a deployment that succeeded and press **Go back to this version**. It runs with the settings, values and images it had then, and KubeNice needs neither the Git server nor CI for it. The last 50 deployments are kept, and the last successful one always.

The next push deploys the newest commit again. Turn automatic deploys off first if you do not want that.

**Going back does not undo everything**, whether you do it or KubeNice does:

- Changes to a database stay, including those a migration made. One-shot services do not run again.
- Data in volumes stays as it is.
- A volume that has grown keeps its size.

Write migrations so that the previous version still works with the new schema, and make a backup before a risky one.

## Change an application that a Git app manages

Its page names the Git app. Image, settings and addresses are changed in the repository or in the settings of the Git app, not on the application, and it cannot be deleted on its own. Restarting, scaling, stopping and starting still work there, and later deployments keep the number of copies you set.

Changes to the settings take effect with the next deployment. A Git app that has deployed successfully cannot switch between a Compose file, YAML and a chart; create a new one for that.

When a commit removes a service, KubeNice deletes the application and keeps its volumes.

## Delete a Git app

**Delete Git app** removes its services and its history. The repository is not touched. The volumes stay in the project unless you choose **Also delete the volumes and their data**. That also deletes the volumes of services that earlier commits removed, and cannot be undone.

## What is not supported

- **Building images.** KubeNice does not build from a Dockerfile. A service with `build:` and no `image:` cannot be deployed; build the image in CI.
- **Submodules and symbolic links.** They are not followed.
- **Large repositories.** One commit can be at most 512 MiB and must arrive within 2 minutes. A single file above about 100 MiB cannot be read; the deployment then fails and says so.
- **Shared volumes.** When two services mount the same volume, each gets its own and they do not share data.
- **Some Compose settings.** Among them are `privileged`, `cap_add`, `devices`, host networking, network aliases, `read_only`, `tmpfs`, `ulimits`, absolute host paths and the Docker socket. The service runs without them, and the deployment lists what was left out under **Not carried over**.

## When something does not work

- **`Instant deploys need a public address, and KubeNice has none set.`** Deployments still work, up to a minute later. See [Connect GitHub](#connect-github).
- **`git repository does not exist or the credential cannot read it`** Check the URL and the credential. With GitHub, check that the App is still installed on the repository. The application keeps running.
- **`git branch or tag not found`** The branch was deleted or renamed, or no tag matches the pattern yet.
- **`a value is missing for SMTP_PASSWORD`** Set it in the settings of the Git app and press **Deploy now**.
- **`the repository uses Secrets of the project that it may not use: ["smtp"]; allow them in the settings of the Git app`** Allow the Secret if the repository should read it, then press **Deploy now**.
- **`These services need an image to be built first: web`** Add `image:` to the service and build it in CI.
- **`db already exists in the project and was not created by this Git app; use another project for one of them`** Do what it says, or rename the service.
- **`CI run test ended as failure`** Open the link in the message, fix the run and push again.
- **`CI did not finish within 60 minutes`** Check whether the run is stuck, or raise the limit.
- **`Nothing this Git app uses has changed`** This is not an error. The commit changed only files the application does not use, such as a README.
- **`web cannot start: ImagePullBackOff`** The image does not exist, or the project has no credential for its registry.
- **`web keeps crashing (exit code 1)`** Read the end of the log in the deployment.
- **`web was not ready within 10 minutes`** Check the health check and the port, or raise the time to become ready.
- **`dependencies of the chart in "chart" are not in its charts/ directory`** Run `helm dependency build` and commit `charts/`.
- **`resource ... is not allowed in project namespaces`** Remove that object from the repository, or have an administrator install it separately.
