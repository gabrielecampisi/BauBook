using Workerd = import "/workerd/workerd.capnp";
const config :Workerd.Config = (
  services = [(name = "provider-fetch-regression", worker = (
    modules = [
      (name = "workerd-fetch-fixture.mjs", esModule = embed "workerd-fetch-fixture.mjs"),
      (name = "provider-fetch.mjs", esModule = embed "../runtime/family/provider-fetch.mjs")
    ],
    compatibilityDate = "2025-05-01",
    compatibilityFlags = ["nodejs_compat"]
  ))]
);
