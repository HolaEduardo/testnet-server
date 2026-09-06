import { SignerClient } from './signer-client.js';
export * from "./";

class LinealQuorum {

  constructor() {
    this.signerClient = new SignerClient();
  }

  init() {
    this.wallet = this.signerClient.connectMachine().then();
  }

  getWallet() {
    return this.wallet;
  }

  getDeviceIdentity() {
    return this.signerClient.getToken()
  }
}