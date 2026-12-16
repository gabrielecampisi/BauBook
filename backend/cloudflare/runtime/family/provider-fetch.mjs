// Workers' native fetch requires its original global receiver. Never store
// globalThis.fetch directly as a method of a provider instance.
export const providerFetch=(...args)=>globalThis.fetch(...args);
