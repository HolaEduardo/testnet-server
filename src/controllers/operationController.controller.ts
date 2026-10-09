import { Controller, Post, Body, Headers, BadRequestException } from '@nestjs/common';
import { OperationService } from '../services/signingServices/operation.service';
@Controller('/operation')
export class InstitutionalController {

  constructor(
    private readonly operationSenderService: OperationService
  ) { }
  @Post('/send-multisig-operation')
  async sendMultiSigOperation(
    @Headers('authorization') authHeader: string,
    @Headers('x-api-key') apiKey: string,
    @Body('contractAddress') contractAddress: string,
    @Body('contractName') contractName: string,
    @Body('functionName') functionName: string,
    @Body('args') args: any[],
  ) {
    if (!authHeader) {
      throw new BadRequestException('Authorization Bearer token is required');
    }
    return await this.operationSenderService.execute(apiKey, authHeader, args, contractName, contractAddress, functionName);
  }

  @Post('/send-operation')
  async sendInstitutionalOperation(
    @Headers('authorization') authHeader: string,
    @Headers('x-api-key') apiKey: string,
    @Body('contractAddress') contractAddress: string,
    @Body('contractName') contractName: string,
    @Body('functionName') functionName: string,
    @Body('args') args: any[],
  ) {
    if (!authHeader) {
      throw new BadRequestException('Authorization Bearer token is required');
    }
    return await this.operationSenderService.execute(apiKey, authHeader, args, contractName, contractAddress, functionName);
  }

  @Post('/send-multisig-operation')
  async sendMultiSigOperation(
      @Headers('authorization') authHeader: string,
      @Headers('x-api-key') apiKey: string,
      @Body('contractAddress') contractAddress: string,
      @Body('contractName') contractName: string,
      @Body('functionName') functionName: string,
      @Body('args') args: any[],
  ) {
    if (!authHeader) {
      throw new BadRequestException('Authorization Bearer token is required');
    }
    return await this.operationSenderService.execute(authHeader, args, contractName, contractAddress, functionName);
  }

  @Post('/send-raw-operation')
  async sendRawOperation(
    @Headers('authorization') authHeader: string,
    @Body('contractAddress') contractAddress: string,
    @Body('contractName') contractName: string,
    @Body('functionName') functionName: string,
    @Body('args') args: any[],
  ) {
    if (!authHeader) {
      throw new BadRequestException('Authorization Bearer token is required');
    }
    return await this.operationSenderService.executeEOA(authHeader, args, contractName, contractAddress, functionName);
  }

  @Post('/read-contract')
  async readContract(
    @Headers('authorization') authHeader: string,
    @Body('contractAddress') contractAddress: string,
    @Body('contractName') contractName: string,
    @Body('functionName') functionName: string,
    @Body('args') args: any[],
  ) {
    if (!authHeader) {
      throw new BadRequestException('Authorization Bearer token is required');
    }
    return await this.operationSenderService.readState(authHeader, args, contractName, contractAddress, functionName);
  }

}