import { Web3Auth } from '@web3auth/node-sdk';

// Client ID usado en la arquitectura actual
const WEB3AUTH_CLIENT_ID =
  'BOwbZGefeWhOU0LEa9G-VjMl21fQasOzM3_38SZcxgHfOZ70ejh6Supx-cpti_cPJ5NAOo1dTSC01wOoLYy5HYk';

export class Web3AuthManager {
  private static instance: Web3Auth | null = null;
  private static initialized = false;

  static getInstance(): Web3Auth {
    if (!this.instance) {
      this.instance = new Web3Auth({
        clientId: WEB3AUTH_CLIENT_ID,
        web3AuthNetwork: 'sapphire_devnet',
        enableLogging: false,
      });
    }
    return this.instance;
  }

  static async connect(idToken: string, verifierName: string) {
    const auth = this.getInstance();
    if (!this.initialized) {
      await auth.init();
      this.initialized = true;
    }

    try {
      const result = await auth.connect({
        idToken,
        authConnectionId: verifierName,
      });
      return result;
    } catch (error) {
      console.error('❌ Web3Auth Manager Connection Error:', error);
      throw error;
    }
  }
}
