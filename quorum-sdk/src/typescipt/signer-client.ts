import axios from 'axios';
import { AuthResponse } from '../types';

export class SignerClient {
  private userWallet: string | null = null;
  private clientToken: string | null = null;
  private configuration;

  constructor() {}

  /**
   * Autentica la session del backend con el Signer Server
   */
  async getWalletToken(token: string) {
    const response = await axios.post<any>(
      `${this.configuration.demos}/token/info/?tokenId=${token}`,
    );
    return response.data;
  }

  async connect(token: string) {
    const response = await axios.post<any>(
      `${this.configuration.demos}/wallet/me`,
    );
    return response.data;
  }

  async getSigner(signer: string) {
    return await axios.post<any>(`${signer}/token/info`);
  }

  getConfigServer() {
    return this.configuration;
  }

  /**
   * Solicita una firma al servidor usando el JWT de sesion
   */
  async requestSignature(payload: any) {
    if (!this.userWallet)
      throw new Error('Linear Quorum: Session not authenticated');

    return await axios.post(
      `${this.configuration.demos}/signer/sign`,
      payload,
      {
        headers: { Authorization: `Bearer ${this.clientToken}` },
      },
    );
  }

  setToken(token: string) {
    this.clientToken = token;
  }
}
