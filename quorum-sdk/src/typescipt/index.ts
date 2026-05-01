import { SignerClient } from './signer-client';
import { ServerWallet } from './wallet';

export class LinearQuorumSDK {
  private signer: SignerClient;
  private config;

  constructor() {}

  /**
   * Autentica la sesion institucional
   */
  async connect(wallet: string): Promise<void> {
    const response = await this.signer.authenticate(wallet);
    return response.data;
  }

  async signTransaction(payload = {}) {
    return await this.signer.requestSignature(payload);
  }
}

export * from './signer-client';
export * from '../types';
export * from './contracts';
export * from './config';
export * from './wallet';
