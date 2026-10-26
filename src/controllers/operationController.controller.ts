import { Controller, Post, Body, Headers, BadRequestException } from '@nestjs/common';
import { OperationService } from '../services/signingServices/operation.service';
@Controller('/operation')
export class InstitutionalController {

  constructor(
    private readonly operationSenderService: OperationService
  ) { }

  @Post('/send-operation')
  async sendInstitutionalOperation(
    @Headers('q-user-token') userToken: string,
    @Headers('q-server-token') serverToken: string,
    @Headers('q-institution-id') institutionId: string,
    @Body('contractAddress') contractAddress: string,
    @Body('contractName') contractName: string,
    @Body('functionName') functionName: string,
    @Body('args') args: any[],
  ) {
    if (!userToken) {
      throw new BadRequestException('Authorization Bearer token is required');
    }
    return await this.operationSenderService.execute(institutionId, serverToken, userToken, args, contractName, contractAddress, functionName);
  }

  @Post('/send-only-servers')
  async sendOnlyServers(
    @Headers('q-server-token') serverToken: string,
    @Headers('q-institution-id') institutionId: string,
    @Body('contractAddress') contractAddress: string,
    @Body('contractName') contractName: string,
    @Body('functionName') functionName: string,
    @Body('args') args: any[],
  ) {
    if (!serverToken) {
      throw new BadRequestException('Authorization Bearer token is required');
    }
    return await this.operationSenderService.executeOnlyServers(institutionId, serverToken, args, contractName, contractAddress, functionName);
  }

  @Post('/send-transaction')
  async sendTransaction(
    @Headers('q-server-token') serverToken: string,
    @Headers('q-institution-id') institutionId: string,
    @Body('contractAddress') contractAddress: string,
    @Body('contractName') contractName: string,
    @Body('functionName') functionName: string,
    @Body('args') args: any[],
  ) {
    if (!serverToken) {
      throw new BadRequestException('Authorization Bearer token is required');
    }
    return await this.operationSenderService.executeTransaction(institutionId, serverToken, args, contractName, contractAddress, functionName);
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