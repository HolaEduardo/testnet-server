import { Body, Controller, Get, Param, Post, Headers, Query } from '@nestjs/common';
import { WalletService } from "../services/walletServices/wallet.service";
import { MessageSignerService } from '../services/signingServices/messageSigner.service';
import OperationSenderService from '../services/signingServices/operationSender.service';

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
    private readonly operationSenderService: OperationSenderService,
  ) { }


  @Get('me')
  async getTransactionStatus(@Headers('authorization') authHeader: string) {
    return await this.walletService.userConnectWithToken(authHeader, true);
  }

  @Post('sign-message')
  async signMessage(
    @Headers('authorization') authHeader: string,
    @Body('message') message: string,
  ) {
    const token = authHeader.replace("Bearer ", "");
    return await this.messageSignerService.signMessage(token, message);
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

    const result = await this.operationSenderService.executeFromService(
      wallet,
      [
        {
          to: body.contractAddress as `0x${string}`,
          abi: ERC20_TRANSFER_ABI as any,
          functionName: 'transfer',
          args: [body.to, amountInSmallestUnit],
        },
      ],
      `ERC20 Transfer ${body.amount} to ${body.to}`,
    );

    return result;
  }
}
