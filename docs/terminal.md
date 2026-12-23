# Terminals in apps and databases

English · [Tiếng Việt](vi/terminal.md)

KubeNice can open a shell in a running container from the console. Terminals are off after installation, and an update does not turn them on. Once they are on, only administrators and the people you name can open one.

A shell can do whatever its container can: read environment variables, mounted Secrets and files. In a database container that means all data and passwords. Give this access to few people.

## Turning terminals on

An administrator opens **Platform → Setup & updates → Terminals → Manage terminals** and chooses **Turn on terminals**. The same button appears when an administrator chooses **Open terminal** while they are off. KubeNice then changes its own Helm release and restarts, so the console is away for about a minute. Databases and apps keep running. **Turn off terminals** is in the same place; it ends the terminals that are open.

Turning them on also allows KubeNice to run commands in Pods (`create` on `pods/exec`) in the namespaces of your projects, and nowhere else. It needs the permission `platform:manage`, which only Admin has among the built-in roles, and the audit log records it as `platform.terminals.set`.

The button uses the same ServiceAccount as the update button. With [`selfUpdate.enabled=false`](install.md#update) the console shows the command to run instead. Put the version you have in place of `<version>`, because Helm otherwise takes the newest one:

```sh
helm upgrade kubenice oci://ghcr.io/kubenice/charts/kubenice \
  --namespace kubenice-system --version <version> \
  --reset-then-reuse-values --set terminal.enabled=true
```

Without the chart, set `KUBENICE_TERMINAL=true`. The kubeconfig user then needs `create` on `pods/exec` in the project namespaces.

## Giving access

Go to **Platform → Setup & updates → Terminals**. The page lists everyone who can open a terminal, in which projects, and which role it comes from. **Give access** asks for a person, then for app containers, database containers or both, each in chosen projects or in all of them.

| Access | Permission | Built-in role |
|---|---|---|
| App containers | `apps:terminal` | App terminal, Admin |
| Database containers | `databases:terminal` | Database terminal, Admin |

Developer and DBA do not include terminals. If you remove access while a terminal is open, that terminal ends within 15 seconds.

## Opening a terminal

**Open terminal** is on the page of a Pod and beside each instance of an app or database. The terminal opens at the bottom of the console and stays there while you move between pages. ``Ctrl+` `` moves between the page and the terminal.

A terminal ends after 15 minutes without input or output, and after 4 hours in any case. It also ends when you sign out, close the browser tab, or when KubeNice restarts. One account can have 5 open at once.

When a terminal ends, its shell ends too, but a program that is at work in it goes on in the container. Stop it with `Ctrl+C` first if it should not.

KubeNice runs `bash` when the container has it and `sh` otherwise. An image without a shell cannot have a terminal.

## Where terminals never open

- System Pods, such as those of Kubernetes, KubeBlocks and Longhorn
- Containers that can reach the machine: privileged ones, those that mount a directory of the machine, those that share its processes or network, and those beside such a container when the Pod shares processes
- The backup and restore Pods of databases

## What is recorded

The audit log holds `platform.terminals.set` when somebody turns terminals on or off, `terminal.open` for every attempt, refused ones too, and `terminal.close` with the duration and the reason. Both name the person, their address, the Pod and the container. KubeNice does not record what is typed or shown.

## Behind a proxy

A terminal uses a WebSocket at `/api/v1/terminals/`. ingress-nginx and Traefik pass it through as they are. A plain nginx needs these lines:

```nginx
proxy_http_version 1.1;
proxy_set_header Upgrade $http_upgrade;
proxy_set_header Connection "upgrade";
proxy_set_header Host $http_host;
```

KubeNice accepts a terminal only from its own pages. If the proxy changes the `Host` header, set `--external-url` to the address people open.

When the console is open over plain HTTP, what you type travels unencrypted between your browser and KubeNice. The terminal says so while it is open.
