import { Injectable } from '@nestjs/common';

@Injectable()
export class RouteService {
  constructor() {}

  async initPoolRequestToInstitutional(
      dto: { serverList: any[]; calls: any },
      endpoint: string,
  ) {
    for (let i = 0; i < dto.serverList.length; i++) {
      const response = await fetch(
          `${dto.serverList[i].dns + dto.serverList[i].port}/${endpoint}`,
          {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify({ body: dto.calls }),
          },
      );

      if (response.status === 201) {
        return response.json();
      }
    }
  }
}