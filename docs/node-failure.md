# When a node dies

English · [Tiếng Việt](vi/node-failure.md)

About 45 seconds after a node loses power, Kubernetes reports it as not Ready. After five more minutes it starts your apps again on other nodes. A database instance does not move by itself: its pod stays `Terminating` on the dead node, because Kubernetes cannot tell a machine that is off from one that only lost its network. If that was the database's only instance, the database is down until someone confirms that the machine is off.

You do not have to wait the five minutes. As soon as the node is not Ready, you can bring its workloads back from the console.

## Bring the workloads back

You need the permission `platform:operate`, and at least one other node that accepts workloads.

1. Make sure the machine is powered off. Pull the plug or stop the virtual machine if you are not certain.
2. Open **Platform → Nodes** and choose the node. The page of an affected database links to it.
3. Choose **Recover workloads**, tick that the machine is powered off, and confirm.

**Never confirm for a machine that still runs.** A database could then run on two nodes and write to the same data twice, and changes are lost. KubeNice refuses when the machine answers on its SSH port or on port 10250, and when it cannot reach the other nodes either. It cannot notice a machine that runs but is cut off from the network, so check that yourself.

KubeNice puts the Kubernetes taint `node.kubernetes.io/out-of-service` on the node. The pods leave the node within seconds and start on the others. The database is back once its images are there and it has started.

A volume that exists only on the dead node, such as one of the class `local-path`, cannot move. The dialog names these volumes, and the pods that use them wait until the machine is back.

## Put the node back

When the machine runs again, its page says so. Nothing starts on the node until you choose **Return to service**.

Without the console, the same two steps are:

```sh
kubectl taint node <node> node.kubernetes.io/out-of-service=nodeshutdown:NoExecute
kubectl taint node <node> node.kubernetes.io/out-of-service-
```

`kubectl` does not check whether the machine still runs.

## What this cannot fix

All of this needs a working control plane. If the only control-plane node dies, or one of two, the cluster cannot start anything elsewhere until that machine is back.
