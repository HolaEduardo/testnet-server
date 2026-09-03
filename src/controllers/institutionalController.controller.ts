import { Controller, Post, Body, Headers, BadRequestException } from '@nestjs/common';
import { WalletService } from "../services/walletServices/wallet.service";
import { LinealInstitutionalService } from "../services/institutionalServices/linealInstitutional.service";
import axios from 'axios';

@Controller('/institution')
export class InstitutionalController {

  constructor(
    private readonly institutionalService: LinealInstitutionalService,
    private readonly walletService: WalletService,
  ) { }

  @Post('/issue-identity')
  async issueIdentity(
    @Headers('authorization') authHeader: string,
    @Body('institutionAddress') institutionAddress: string,
    @Body('username') username: string,
    @Body('imageURI') imageURI: string,
  ) {
    if (!authHeader) {
      throw new BadRequestException('Authorization Bearer token is required');
    }
    const wallet = await this.walletService.userConnectWithToken(authHeader);
    return await this.institutionalService.issueIdentity(institutionAddress, username, imageURI, wallet);
  }

  @Post('/link-identity')
  async linkIdentity(
    @Headers('authorization') authHeader: string,
    @Body('institutionAddress') institutionAddress: string,
    @Body('identityAddress') identityAddress: string,
  ) {
    if (!authHeader) {
      throw new BadRequestException('Authorization Bearer token is required');
    }
    const wallet = await this.walletService.userConnectWithToken(authHeader);
    return await this.institutionalService.linkIdentity(institutionAddress, identityAddress, wallet);
  }

  @Post('/create-sub-account')
  async createSubAccount(
    @Headers('authorization') authHeader: string,
    @Body('institutionAddress') institutionAddress: string,
    @Body('accountName') accountName: string,
  ) {
    if (!authHeader) {
      throw new BadRequestException('Authorization Bearer token is required');
    }

    const token: any = await this.getWalletToken(authHeader.replace("Bearer ", ""));

    const wallet = await this.walletService.userConnectWithToken(token?.data.token);
    console.log(wallet);
    return await this.institutionalService.createSubAccount(institutionAddress, accountName, wallet);
  }

  @Post('/move-funds-sub-account')
  async moveFundsToSubAccount(
    @Headers('authorization') authHeader: string,
    @Body('institutionAddress') institutionAddress: string,
    @Body('fromAccount') fromAccount: string,
    @Body('toAccount') toAccount: string,
    @Body('tokenAddress') tokenAddress: string,
    @Body('amount') amount: string,
  ) {
    if (!authHeader) {
      throw new BadRequestException('Authorization Bearer token is required');
    }
    const wallet = await this.walletService.userConnectWithToken(authHeader);
    return await this.institutionalService.moveFundsToSubAccount(
      institutionAddress,
      fromAccount,
      toAccount,
      tokenAddress,
      amount,
      wallet
    );
  }

  @Post('/get-sub-accounts')
  async getSubAccounts(
    @Headers('authorization') authHeader: string,
    @Body('institutionAddress') institutionAddress: string,
  ) {
    const wallet = await this.walletService.userConnectWithToken(authHeader);
    return await this.institutionalService.getSubAccounts(wallet, institutionAddress);
  }

  async getWalletToken(token: string): Promise<any> {
    console.log(`[Token] Getting wallet token for: ${token}`);
    return await axios.get<any>(
      'https://auth.qorum.cl/.well-known/test-token?tokenId=${token}'
    );
  }
}