import { BadRequestException, Body, Controller, Get, Headers, Post } from '@nestjs/common';
import { WalletService } from '@linealqorum/nestjs/dist/services/wallet/wallet.service';
import { MessageSignerService } from '@linealqorum/nestjs/dist/services/signing/messageSigner.service';
import { OperationService } from '@linealqorum/nestjs/dist/services/signing/operation.service';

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
  async getWallet(
    @Headers('Authorization') authHeader: string,
    @Body('bundler_url') bundlerUrl: string) {
    if (!authHeader) throw new BadRequestException('Authorization Bearer token is required');
    const raw = authHeader.replace("Bearer ", "").trim().replace(/\s+/g, '');
    const [institutionId, secret] = raw.split("_");
    if (!institutionId || !secret) throw new BadRequestException('Invalid token format');
    return await this.walletService.userConnect(institutionId, secret, false, bundlerUrl);
  }

  @Get('server-identity')
  async getServerIdentity(
    @Headers('Authorization') authHeader: string,
    @Body('bundler_url') bundlerUrl: string | undefined) {
    if (!authHeader) throw new BadRequestException('Authorization Bearer token is required');
    const raw = authHeader.replace("Bearer ", "").trim().replace(/\s+/g, '');
    const [institutionId, secret] = raw.split("_");
    if (!institutionId || !secret) throw new BadRequestException('Invalid token format');
    return await this.walletService.getServerWallet(institutionId, bundlerUrl);
  }

  @Get('v2/me')
  async me(@Headers('authorization') authHeader: string) {
    const raw = authHeader.replace("Bearer ", "").trim().replace(/\s+/g, '');
    const [institutionId, secret] = raw.split("_");
    return await this.walletService.userConnectV2(institutionId, secret, true)
  }

  @Post('sign-message')
  async signMessage(
    @Headers('Authorization') authHeader: string,
    @Body('message') message: string,
    @Body('bundler_url') bundlerUrl: string | undefined
  ) {
    if (!authHeader) throw new BadRequestException('Authorization Bearer token is required');
    const raw = authHeader.replace("Bearer ", "").trim().replace(/\s+/g, '');
    const [institutionId, secret] = raw.split("_");
    if (!institutionId || !secret) throw new BadRequestException('Invalid token format');
    const wallet = await this.walletService.userConnect(institutionId, secret, false, bundlerUrl);
    return await this.messageSignerService.signMessage(institutionId, secret, message);
  }

  @Post('sendTokenTransaction')
  async sendTokenTransaction(
    @Headers('Authorization') authHeader: string,
    @Headers('bundlerUrl') bundlerUrl: string,
    @Body() body: { to: string; amount: string; contractAddress: string; decimals: number },
  ) {
    if (!authHeader) throw new BadRequestException('Authorization Bearer token is required');
    const raw = authHeader.replace("Bearer ", "").trim().replace(/\s+/g, '');
    const [institutionId, secret] = raw.split("_");
    if (!institutionId || !secret) throw new BadRequestException('Invalid token format');
    const wallet = await this.walletService.userConnect(institutionId, secret, false, bundlerUrl);
    const parts = body.amount.split('.');
    const wholePart = parts[0] || '0';
    const decimalPart = (parts[1] || '').padEnd(body.decimals, '0').slice(0, body.decimals);
    const amountInSmallestUnit = BigInt(wholePart + decimalPart);

    const receipt = await this.operationSenderService.sendOperations(
      wallet,
      [
        {
          to: body.contractAddress as `0x${string}`,
          abi: ERC20_TRANSFER_ABI as any,
          functionName: 'transfer',
          args: [body.to, amountInSmallestUnit],
        },
      ]
    );

    return JSON.stringify(receipt);
  }
}
