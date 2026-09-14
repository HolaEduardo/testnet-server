import { Body, Controller, Get, Headers, Post } from '@nestjs/common';
import { WalletService } from '../services/walletServices/wallet.service';
import { MessageSignerService } from '../services/signingServices/messageSigner.service';
import { OperationService } from '../services/signingServices/operation.service';
import axios from 'axios';

const ERC20_TRANSFER_ABI = [
  {
    name: 'transfer',
    type: 'function',
    stateMutability: 'nonpayable',
    inputs: [
      { name: 'to', type: 'address' },
      { name: 'amount', type: 'uint256' },
    ],
    outputs: [{ name: '', type: 'bool' }],
  },
] as const;

@Controller('wallet')
export class WalletController {
  constructor(
    private readonly walletService: WalletService,
    private readonly messageSignerService: MessageSignerService,
    private readonly operationSenderService: OperationService,
  ) { }


  @Get('me')
  async getTransactionStatus(@Headers('authorization') authHeader: string) {
    const token: any = await this.getWalletToken(authHeader);
    const wallet = await this.walletService.userConnectWithToken(token.data.token);
    return {
      address: wallet.smartAccount.address,
      eoaAddress: wallet.eoaAccount.address
    }
  }
  async getWalletToken(token: string): Promise<any> {
    console.log(`[Token] Getting wallet token for:${token}`);
    return  await axios.get(`https://auth.qorum.cl/.well-known/test-token?tokenId=${token.replace("Bearer ", "").trim().replace(/\s+/g, '')}`);
  }


  @Post('sign-message')
  async signMessage(
    @Headers('authorization') authHeader: string,
    @Body('message') message: string,
    @Body() body: { to: string; amount: string; contractAddress: string; decimals: number },
  ) {
    const token = authHeader.replace("Bearer ", "");
    return await this.messageSignerService.signMessage(token, message, body);
  }

  @Post('sendTokenTransaction')
  async sendTokenTransaction(
    @Headers('authorization') authHeader: string,
    @Body() body: { to: string; amount: string; contractAddress: string; decimals: number },
  ) {
    const wallet = await this.walletService.userConnectWithToken(authHeader);

    // Parsear amount evitando errores de punto flotante
    const parts = body.amount.split('.');
    const wholePart = parts[0] || '0';
    const decimalPart = (parts[1] || '').padEnd(body.decimals, '0').slice(0, body.decimals);
    const amountInSmallestUnit = BigInt(wholePart + decimalPart);

    const receipt = await this.operationSenderService.sendOperations(
      wallet,
      [
        {
          to: "0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913" as `0x${string}`,
          abi: ERC20_TRANSFER_ABI as any,
          functionName: 'transfer',
          args: [body.to, amountInSmallestUnit],
        },
      ]
    );

    return JSON.stringify(receipt);
  }
}
