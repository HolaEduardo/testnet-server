import OperationSenderService from '../signingServices/operationSender.service';
import { WalletService } from '../walletServices/wallet.service';
import { ConnectedWallet } from '../../interfaces/wallet.interface';

class TransactionService {
  constructor(
    private readonly operationSenderService: OperationSenderService,
    private readonly walletService: WalletService,
  ) { }

  public async signTransaction(tokenId: string, calls: any[]) {
    const  userConnectWithToken: ConnectedWallet =
      await this.walletService. userConnectWithToken(tokenId);
    return await this.operationSenderService.sendOperations(
       userConnectWithToken,
       userConnectWithToken.bundlerClient,
      calls,
    );
  }
}

export default TransactionService;
