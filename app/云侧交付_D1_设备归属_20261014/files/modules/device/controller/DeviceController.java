package xiaozhi.modules.device.controller;

import java.util.List;
import java.util.Map;

import org.apache.commons.lang3.StringUtils;
import org.apache.shiro.authz.annotation.RequiresPermissions;
import org.springframework.beans.BeanUtils;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.Parameter;
import io.swagger.v3.oas.annotations.Parameters;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import xiaozhi.common.constant.Constant;
import xiaozhi.common.exception.ErrorCode;
import xiaozhi.common.page.PageData;
import xiaozhi.common.redis.RedisKeys;
import xiaozhi.common.redis.RedisUtils;
import xiaozhi.common.user.UserDetail;
import xiaozhi.common.utils.Result;
import xiaozhi.modules.agent.dto.AgentChatHistoryDTO;
import xiaozhi.modules.agent.service.AgentChatHistoryService;
import xiaozhi.modules.device.dto.DeviceAddressBookAliasDTO;
import xiaozhi.modules.device.dto.DeviceAddressBookPermissionDTO;
import xiaozhi.modules.device.dto.DeviceManualAddDTO;
import xiaozhi.modules.device.dto.DeviceRegisterDTO;
import xiaozhi.modules.device.dto.DeviceToolsCallReqDTO;
import xiaozhi.modules.device.dto.DeviceUnBindDTO;
import xiaozhi.modules.device.dto.DeviceUpdateDTO;
import xiaozhi.modules.device.entity.DeviceEntity;
import xiaozhi.modules.device.service.DeviceAddressBookService;
import xiaozhi.modules.device.service.DeviceService;
import xiaozhi.modules.device.vo.DeviceMineVO;
import xiaozhi.modules.device.vo.DeviceSessionVO;
import xiaozhi.modules.device.vo.UserShowDeviceListVO;
import xiaozhi.modules.security.user.SecurityUser;
import xiaozhi.modules.sys.service.SysParamsService;

@Tag(name = "设备管理")
@RestController
@RequestMapping("/device")
public class DeviceController {
    private final DeviceService deviceService;
    private final DeviceAddressBookService deviceAddressBookService;
    private final RedisUtils redisUtils;
    private final SysParamsService sysParamsService;
    private final AgentChatHistoryService agentChatHistoryService;

    public DeviceController(DeviceService deviceService, DeviceAddressBookService deviceAddressBookService,
            RedisUtils redisUtils, SysParamsService sysParamsService,
            AgentChatHistoryService agentChatHistoryService) {
        this.deviceService = deviceService;
        this.deviceAddressBookService = deviceAddressBookService;
        this.redisUtils = redisUtils;
        this.sysParamsService = sysParamsService;
        this.agentChatHistoryService = agentChatHistoryService;
    }

    @PostMapping("/bind/{agentId}/{deviceCode}")
    @Operation(summary = "绑定设备")
    @RequiresPermissions("sys:role:normal")
    public Result<Void> bindDevice(@PathVariable String agentId, @PathVariable String deviceCode) {
        deviceService.deviceActivation(agentId, deviceCode);
        return new Result<>();
    }

    @PostMapping("/register")
    @Operation(summary = "注册设备")
    public Result<String> registerDevice(@RequestBody DeviceRegisterDTO deviceRegisterDTO) {
        String macAddress = deviceRegisterDTO.getMacAddress();
        if (StringUtils.isBlank(macAddress)) {
            return new Result<String>().error(ErrorCode.MCA_NOT_NULL);
        }
        // 生成六位验证码
        String code;
        String key;
        String existsMac = null;
        do {
            code = String.valueOf(Math.random()).substring(2, 8);
            key = RedisKeys.getDeviceCaptchaKey(code);
            existsMac = (String) redisUtils.get(key);
        } while (StringUtils.isNotBlank(existsMac));

        redisUtils.set(key, macAddress);
        return new Result<String>().ok(code);
    }

    @GetMapping("/bind/{agentId}")
    @Operation(summary = "获取已绑定设备")
    @RequiresPermissions("sys:role:normal")
    public Result<List<UserShowDeviceListVO>> getUserDevices(@PathVariable String agentId) {
        UserDetail user = SecurityUser.getUser();
        List<UserShowDeviceListVO> devices = deviceService.getUserDeviceList(user.getId(), agentId);
        return new Result<List<UserShowDeviceListVO>>().ok(devices);
    }

    /**
     * 获取当前登录用户的全部设备（分页）。
     *
     * 归属只认 (当前 token 用户, ai_device.user_id)：不接受任何客户端传入的 userId，
     * 也不按 agentId 过滤，因此 agent_id 为空的设备（例如尚未绑定角色的设备）同样会返回。
     * 刻意不返回 online 字段：现网没有可用的在线数据源（server.mqtt_manager_api 未配置），
     * 用 false 冒充会误导客户端；请使用 lastSeenAt 作为“最近见过”的信号。
     * 失败语义：body code 403 = 该设备不属于当前用户；body code 401 = token 失效。
     */
    @GetMapping("/mine")
    @Operation(summary = "获取当前用户全部设备（分页）")
    @RequiresPermissions("sys:role:normal")
    @Parameters({
            @Parameter(name = Constant.PAGE, description = "当前页码，从1开始", required = true),
            @Parameter(name = Constant.LIMIT, description = "每页显示记录数", required = true),
    })
    public Result<PageData<DeviceMineVO>> getMyDevices(
            @Parameter(hidden = true) @RequestParam Map<String, Object> params) {
        UserDetail user = SecurityUser.getUser();
        return new Result<PageData<DeviceMineVO>>().ok(deviceService.getMyDevicePage(user.getId(), params));
    }

    /**
     * 获取某个设备的会话列表（按设备聚合，跨智能体）。
     *
     * 换语言/换角色后，同一台设备会出现多个 agentId 的会话，因此这里按 mac 聚合、每行带 agentId，
     * 而不是像 /agent/{id}/sessions 那样先按智能体过滤再拼接。
     */
    @GetMapping("/{macAddress}/sessions")
    @Operation(summary = "获取设备会话列表（按设备聚合，跨智能体）")
    @RequiresPermissions("sys:role:normal")
    @Parameters({
            @Parameter(name = Constant.PAGE, description = "当前页码，从1开始", required = true),
            @Parameter(name = Constant.LIMIT, description = "每页显示记录数", required = true),
    })
    public Result<PageData<DeviceSessionVO>> getDeviceSessions(@PathVariable String macAddress,
            @Parameter(hidden = true) @RequestParam Map<String, Object> params) {
        DeviceEntity device = currentUserDevice(macAddress);
        if (device == null) {
            return new Result<PageData<DeviceSessionVO>>().error(403, "无权访问该设备");
        }
        return new Result<PageData<DeviceSessionVO>>().ok(
                agentChatHistoryService.getSessionListByMacAddress(macAddress, device.getCreateDate(), params));
    }

    /**
     * 获取某个设备下、某个会话的聊天记录。
     *
     * 双重校验：设备必须属于当前用户，且该 sessionId 必须真的属于这台设备，
     * 避免用 (agentId, sessionId) 这种不带设备维度的组合读到别的设备的历史。
     */
    @GetMapping("/{macAddress}/chat-history/{sessionId}")
    @Operation(summary = "获取设备下某个会话的聊天记录")
    @RequiresPermissions("sys:role:normal")
    public Result<List<AgentChatHistoryDTO>> getDeviceChatHistory(@PathVariable String macAddress,
            @PathVariable String sessionId) {
        DeviceEntity device = currentUserDevice(macAddress);
        if (device == null) {
            return new Result<List<AgentChatHistoryDTO>>().error(403, "无权访问该设备");
        }
        if (!agentChatHistoryService.isSessionOwnedByMacAddress(sessionId, macAddress, device.getCreateDate())) {
            return new Result<List<AgentChatHistoryDTO>>().error(403, "无权访问该会话");
        }
        return new Result<List<AgentChatHistoryDTO>>()
                .ok(agentChatHistoryService.getChatHistoryByMacAddress(macAddress, sessionId, device.getCreateDate()));
    }

    /**
     * 当前登录用户名下、该 MAC 对应的设备行；设备不存在、未登录或不属于当前用户时返回 null。
     *
     * 返回设备行而不是 boolean，是为了同时拿到 create_date 作为「当前绑定纪元」：解绑会物理删除
     * ai_device 行，重新绑定插入新行（create_date = 绑定时刻），所以早于该时刻的历史属于上一个
     * 绑定者，当前用户一律不可见（保守策略：不迁移旧数据、不把旧记录算成新 owner 的）。
     */
    private DeviceEntity currentUserDevice(String macAddress) {
        if (StringUtils.isBlank(macAddress)) {
            return null;
        }
        DeviceEntity device = deviceService.getDeviceByMacAddress(macAddress);
        UserDetail user = SecurityUser.getUser();
        if (device == null || user == null || user.getId() == null || !user.getId().equals(device.getUserId())) {
            return null;
        }
        return device;
    }

    /**
     * 设备是否属于当前登录用户。设备不存在或未登录都返回 false（对外统一 403，不区分“不存在”，避免枚举）。
     */
    private boolean isDeviceOwnedByCurrentUser(String macAddress) {
        return currentUserDevice(macAddress) != null;
    }

    @PostMapping("/bind/{agentId}")
    @Operation(summary = "设备在线接口")
    @RequiresPermissions("sys:role:normal")
    public Result<String> forwardToMqttGateway(@PathVariable String agentId, @RequestBody String requestBody) {
        try {
            return new Result<String>().ok(deviceService.getDeviceOnlineData(agentId));
        } catch (Exception e) {
            return new Result<String>().error("转发请求失败: " + e.getMessage());
        }
    }

    @PostMapping("/unbind")
    @Operation(summary = "解绑设备")
    @RequiresPermissions("sys:role:normal")
    public Result<Void> unbindDevice(@RequestBody DeviceUnBindDTO unDeviveBind) {
        UserDetail user = SecurityUser.getUser();
        deviceService.unbindDevice(user.getId(), unDeviveBind.getDeviceId());
        return new Result<Void>();
    }

    @PutMapping("/update/{id}")
    @Operation(summary = "更新设备信息")
    @RequiresPermissions("sys:role:normal")
    public Result<Void> updateDeviceInfo(@PathVariable String id, @Valid @RequestBody DeviceUpdateDTO deviceUpdateDTO) {
        DeviceEntity entity = deviceService.selectById(id);
        if (entity == null) {
            return new Result<Void>().error("设备不存在");
        }
        UserDetail user = SecurityUser.getUser();
        if (!entity.getUserId().equals(user.getId())) {
            return new Result<Void>().error("设备不存在");
        }
        BeanUtils.copyProperties(deviceUpdateDTO, entity);
        if (!deviceService.updateById(entity)) {
            return new Result<Void>().error(ErrorCode.UPDATE_DATA_FAILED);
        }
        return new Result<Void>();
    }

    @PostMapping("/manual-add")
    @Operation(summary = "手动添加设备")
    @RequiresPermissions("sys:role:normal")
    public Result<Void> manualAddDevice(@RequestBody @Valid DeviceManualAddDTO dto) {
        UserDetail user = SecurityUser.getUser();
        deviceService.manualAddDevice(user.getId(), dto);
        return new Result<>();
    }

    @PostMapping("/tools/list/{deviceId}")
    @Operation(summary = "获取设备工具列表")
    @RequiresPermissions("sys:role:normal")
    public Result<Object> getDeviceTools(@PathVariable String deviceId) {
        Object toolsData = deviceService.getDeviceTools(deviceId);
        if (toolsData == null) {
            return new Result<Object>().error(ErrorCode.DEVICE_NOT_EXIST);
        }

        return new Result<Object>().ok(toolsData);
    }

    @PostMapping("/tools/call/{deviceId}")
    @Operation(summary = "调用设备工具")
    @RequiresPermissions("sys:role:normal")
    public Result<Object> callDeviceTool(@PathVariable String deviceId,
            @Valid @RequestBody DeviceToolsCallReqDTO request) {
        String toolName = request.getName();
        Map<String, Object> arguments = request.getArguments();

        Object result = deviceService.callDeviceTool(deviceId, toolName, arguments);
        if (result == null) {
            return new Result<Object>().error(ErrorCode.DEVICE_NOT_EXIST);
        }

        Result<Object> response = new Result<Object>();
        response.setMsg("Tools called successfully");
        return response.ok(result);
    }

    @GetMapping("/address-book/{macAddress}")
    @Operation(summary = "获取设备通讯录")
    @RequiresPermissions("sys:role:normal")
    public Result<Object> getAddressBook(@PathVariable String macAddress) {
        return new Result<Object>().ok(deviceAddressBookService.getAddressBookList(macAddress));
    }

    @GetMapping("/address-book/call")
    @Operation(summary = "根据昵称发起呼叫")
    public Result<Map<String, Object>> callByNickname(String callerMac, String nickname,
            @RequestParam(required = false, defaultValue = "false") boolean answer) {
        Map<String, Object> result = deviceAddressBookService.callByNickname(callerMac, nickname, answer);
        if (result == null) {
            return new Result<Map<String, Object>>().error("未找到对应设备");
        }
        return new Result<Map<String, Object>>().ok(result);
    }

    @PutMapping("/address-book/alias")
    @Operation(summary = "更新设备通讯录别名")
    @RequiresPermissions("sys:role:normal")
    public Result<Void> updateAlias(@Valid @RequestBody DeviceAddressBookAliasDTO dto) {
        UserDetail user = SecurityUser.getUser();
        DeviceEntity callerDevice = deviceService.getDeviceByMacAddress(dto.getMacAddress());
        if (callerDevice == null || !callerDevice.getUserId().equals(user.getId())) {
            return new Result<Void>().error("无权限操作该设备");
        }
        deviceAddressBookService.saveOrUpdate(dto.getMacAddress(), dto.getTargetMac(), dto.getAlias(), null);
        return new Result<Void>();
    }

    @PutMapping("/address-book/permission")
    @Operation(summary = "更新设备通讯录权限")
    @RequiresPermissions("sys:role:normal")
    public Result<Void> updatePermission(@Valid @RequestBody DeviceAddressBookPermissionDTO dto) {
        UserDetail user = SecurityUser.getUser();
        DeviceEntity callerDevice = deviceService.getDeviceByMacAddress(dto.getMacAddress());
        if (callerDevice == null || !callerDevice.getUserId().equals(user.getId())) {
            return new Result<Void>().error("无权限操作该设备");
        }
        deviceAddressBookService.saveOrUpdate(dto.getMacAddress(), dto.getTargetMac(), null, dto.getHasPermission());
        return new Result<Void>();
    }
}
