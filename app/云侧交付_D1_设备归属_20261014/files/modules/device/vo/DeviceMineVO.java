package xiaozhi.modules.device.vo;

import io.swagger.v3.oas.annotations.media.Schema;
import lombok.Data;

/**
 * 当前登录用户的设备（按用户归属，不按智能体过滤）。
 *
 * 字段命名对齐 App 侧契约：mac / deviceId / agentId / alias / bindTime / lastSeenAt / firmware / modelHint。
 * 这里刻意没有 online 字段：现网唯一可用的在线数据源是外部 MQTT manager（server.mqtt_manager_api），
 * 当前部署并未配置它，用 false 冒充“离线”会误导客户端；客户端请改用 lastSeenAt 判断“最近见过”。
 */
@Data
@Schema(description = "当前用户设备VO（设备归属按 user_id + mac）")
public class DeviceMineVO {

    @Schema(description = "设备MAC地址，设备侧唯一标识")
    private String mac;

    @Schema(description = "设备主键ID，用于 /device/update/{id}、/device/tools/* 等接口")
    private String deviceId;

    @Schema(description = "当前绑定的智能体ID；未绑定角色(例如机器狗/待配置)时为 null")
    private String agentId;

    @Schema(description = "设备别名")
    private String alias;

    @Schema(description = "绑定时间戳（毫秒）", type = "string", example = "1783689702000")
    private Long bindTime;

    @Schema(description = "最近一次设备check-in时间戳（毫秒），无记录时为 null", type = "string", example = "1783689702000")
    private Long lastSeenAt;

    @Schema(description = "设备固件/APP版本")
    private String firmware;

    @Schema(description = "设备型号(board)")
    private String modelHint;

}
