import { Injectable } from '@nestjs/common';
import { SignerClient, LinearQuorumSDK } from '../../../quorum-sdk/src/typescipt';

/**
 * Service to manage server-side wallets using Web3Auth and custom JWKS.
 */
@Injectable()
class QuorumService {
  constructor(
    private readonly signerClient: SignerClient,
    private readonly linearQuorum: LinearQuorumSDK,
  ) {}

  authenticate(signer: string): Promise<any> {
    return this.linearQuorum.connect(signer);
  }
  getConfigServer(): any {
    return this.signerClient.getConfigServer();
  }
}

export default QuorumService;
