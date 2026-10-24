package xiaozhi.modules.device.vo;

import java.time.LocalDateTime;

import io.swagger.v3.oas.annotations.media.Schema;
import lombok.Data;

/**
 * 设备维度的会话列表项。
 *
 * 与 AgentChatSessionDTO 的区别：会话按设备(MAC)聚合，因此多带 mac 与 agentId。
 * 同一台设备换语言/换角色后会产生多个 agentId 的会话，客户端需要靠 agentId 区分人设/语言，
 * 但不能拿 agentId 当隔离键（隔离键是“当前用户 + 设备”）。
 */
@Data
@Schema(description = "设备会话列表VO")
public class DeviceSessionVO {

    @Schema(description = "会话ID")
    private String sessionId;

    @Schema(description = "设备MAC地址")
    private String mac;

    @Schema(description = "该会话使用的智能体ID（换语言/换角色后同一设备会有多个）")
    private String agentId;

    @Schema(description = "会话时间")
    private LocalDateTime createdAt;

    @Schema(description = "聊天条数")
    private Integer chatCount;

    @Schema(description = "会话标题")
    private String title;

}
