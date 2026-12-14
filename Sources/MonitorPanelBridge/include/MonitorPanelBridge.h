#import <Foundation/Foundation.h>
#import <stdint.h>

/// MonitorPanel.framework를 불러오고 MPDisplay 회전 API를 쓸 수 있는지 확인한다.
BOOL MPBridgeIsAvailable(void);

/// 내장 화면 회전을 비동기로 요청한다. 요청을 보내지 못하면 NO.
BOOL MPBridgeRequestRotation(uint32_t displayID, int degrees);
