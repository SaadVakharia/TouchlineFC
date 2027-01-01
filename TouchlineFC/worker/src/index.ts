import { MatchHubDO } from './matchHub.js';

export { MatchHubDO };

export interface Env {
  MATCH_HUB: DurableObjectNamespace;
}

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    const url = new URL(request.url);
    const region = url.searchParams.get('region') || 'global';
    const id = env.MATCH_HUB.idFromName(region);
    const stub = env.MATCH_HUB.get(id);
    return stub.fetch(request);
  },
};
