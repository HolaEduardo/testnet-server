import { Injectable, Logger } from '@nestjs/common';
import { OperationService } from '../signingServices/operation.service';

@Injectable()
export class LinealInstitutionalService {
  constructor(
    private readonly operationSenderService: OperationService,
  ) { }

  /**
   * Vincula un contrato de identidad a la institución
   */

  async sendInstitutionalOperation(contractAddress: string, args: any[], authHeader: string, operationName: string) {
    return await this.operationSenderService.execute(authHeader, args, 'LinealInstitution', contractAddress, operationName);
  }
  /**
   * Obtiene todas las subcuentas creadas por la institución
   */
  async readInstitutionalState(authHeader: string, contractAddress: string, operationName: string) {
    try {
      return await this.operationSenderService.readState(authHeader,'LinealInstitution', contractAddress, operationName);
    } catch (error) {
      throw error;
    }
  }

  async getBankContract(authHeader: string, wallet: any, contractAddress: string) {
    try {
      return await this.readInstitutionalState(authHeader,contractAddress, "institutionBank");
    } catch (error) {
      throw error;
    }
  }
}
