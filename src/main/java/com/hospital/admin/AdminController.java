package com.hospital.admin;

import com.hospital.common.BizException;
import com.hospital.schedule.Schedule;
import com.hospital.setting.SettingService;
import com.hospital.user.User;
import com.hospital.user.UserMapper;
import org.springframework.stereotype.Controller;
import org.springframework.ui.Model;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.servlet.mvc.support.RedirectAttributes;

import javax.servlet.http.HttpSession;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.format.DateTimeParseException;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;

/** 管理端 —— 负责人：冯冠丰：数据看板、科室医生排班公告患者管理、订单、知识库、系统设置 */
@Controller
public class AdminController {

    private final AdminService adminService;
    private final SettingService adminSettingService;
    private final UserMapper adminUserMapper;

    public AdminController(AdminService adminService, SettingService adminSettingService,
                           UserMapper adminUserMapper) {
        this.adminService = adminService;
        this.adminSettingService = adminSettingService;
        this.adminUserMapper = adminUserMapper;
    }

    private void common(Model model, HttpSession session) {
        model.addAttribute("user", (User) session.getAttribute("loginUser"));
    }

    /** 把表单里的金额字符串转成 BigDecimal，格式错误给可读提示而不是 400 白页 */
    private static BigDecimal parseFee(String raw, String label) {
        if (raw == null || raw.trim().isEmpty()) {
            return BigDecimal.ZERO;
        }
        try {
            return new BigDecimal(raw.trim());
        } catch (NumberFormatException e) {
            throw new BizException(label + "必须是数字，例如 10.00");
        }
    }

    // ===== 数据看板 =====

    @GetMapping("/admin")
    public String dashboard(Model model, HttpSession session) {
        common(model, session);
        model.addAttribute("overview", adminService.dashboardOverview());
        model.addAttribute("trend", adminService.regTrend7Days());
        model.addAttribute("deptStats", adminService.countDeptStats());
        return "admin/dashboard";
    }

    /** 看板折线图按区间取数：7d / 30d / 自定义 start-end */
    @GetMapping("/admin/trend")
    @org.springframework.web.bind.annotation.ResponseBody
    public List<Map<String, Object>> trendData(
            @RequestParam(value = "range", required = false, defaultValue = "7d") String range,
            @RequestParam(value = "start", required = false) String start,
            @RequestParam(value = "end", required = false) String end) {
        if ("custom".equals(range)) {
            if (start == null || start.trim().isEmpty()
                    || end == null || end.trim().isEmpty()) {
                return new ArrayList<>();
            }
            try {
                LocalDate from = LocalDate.parse(start.trim());
                LocalDate to = LocalDate.parse(end.trim());
                if (from.isAfter(to)) {
                    LocalDate tmp = from;
                    from = to;
                    to = tmp;
                }
                return adminService.regTrend(from, to);
            } catch (DateTimeParseException e) {
                return new ArrayList<>();
            }
        }
        int days = "30d".equals(range) ? 30 : 7;
        return adminService.regTrend(days);
    }

    // ===== 科室管理 =====

    @GetMapping("/admin/departments")
    public String departments(@RequestParam(required = false) Long editId, Model model, HttpSession session) {
        common(model, session);
        model.addAttribute("depts", adminService.listDepartments());
        model.addAttribute("editing", adminService.getDepartment(editId));
        return "admin/departments";
    }

    @PostMapping("/admin/dept/save")
    public String saveDept(Long id, String name,
                           @RequestParam(value = "baseFee", required = false) String baseFee,
                           String intro, RedirectAttributes ra) {
        try {
            adminService.saveDepartment(id, name, parseFee(baseFee, "基础挂号费"), intro);
            ra.addFlashAttribute("msg", id == null ? "科室已新增" : "科室已更新");
        } catch (BizException e) {
            ra.addFlashAttribute("msg", "保存失败：" + e.getMessage());
        }
        return "redirect:/admin/departments";
    }

    @PostMapping("/admin/dept/del/{id}")
    public String delDept(@PathVariable Long id, RedirectAttributes ra) {
        try {
            adminService.deleteDepartment(id);
            ra.addFlashAttribute("msg", "科室已删除");
        } catch (BizException e) {
            ra.addFlashAttribute("msg", "删除失败：" + e.getMessage());
        }
        return "redirect:/admin/departments";
    }

    // ===== 医生管理 =====

    @GetMapping("/admin/doctors")
    public String doctors(@RequestParam(required = false) Long editId, Model model, HttpSession session) {
        common(model, session);
        model.addAttribute("depts", adminService.listDepartments());
        model.addAttribute("doctors", adminService.listDoctorViews());
        model.addAttribute("editing", adminService.getDoctorForEdit(editId));
        return "admin/doctors";
    }

    @PostMapping("/admin/doctor/save")
    public String saveDoctor(Long id, String username, String realName, Long deptId, String title,
                             @RequestParam(value = "titleFee", required = false) String titleFee,
                             String phone, String intro, String goodAt, RedirectAttributes ra) {
        try {
            adminService.saveDoctor(id, username, realName, deptId, title,
                    parseFee(titleFee, "职称附加费"), phone, intro, goodAt);
            ra.addFlashAttribute("msg", id == null
                    ? "医生已新增，初始登录密码 123456"
                    : "医生信息已更新");
        } catch (BizException e) {
            ra.addFlashAttribute("msg", "保存失败：" + e.getMessage());
        }
        return "redirect:/admin/doctors";
    }

    @PostMapping("/admin/doctor/del/{id}")
    public String delDoctor(@PathVariable Long id, RedirectAttributes ra) {
        try {
            adminService.deleteDoctor(id);
            ra.addFlashAttribute("msg", "医生已删除，其号源、挂号及相关记录已一并清理");
        } catch (BizException e) {
            ra.addFlashAttribute("msg", "删除失败：" + e.getMessage());
        }
        return "redirect:/admin/doctors";
    }

    // ===== 排班放号（建造者）与排班列表 =====

    @GetMapping("/admin/schedules")
    public String schedules(Model model, HttpSession session) {
        common(model, session);
        model.addAttribute("doctors", adminService.listDoctorViews());
        model.addAttribute("schedules", adminService.listSchedules());
        return "admin/schedules";
    }

    @PostMapping("/admin/plan")
    public String makePlan(@RequestParam("doctorId") Long doctorId,
                           @RequestParam("startDate") String startDate,
                           @RequestParam("endDate") String endDate,
                           @RequestParam(value = "slots", required = false) List<String> slots,
                           @RequestParam(value = "countPerSlot", required = false) Integer countPerSlot,
                           @RequestParam(value = "skipWeekend", defaultValue = "false") boolean skipWeekend,
                           RedirectAttributes ra) {
        List<String> timeSlots = (slots == null) ? new ArrayList<>() : slots;
        try {
            int count = adminService.generateSchedulePlan(doctorId,
                    LocalDate.parse(startDate), LocalDate.parse(endDate),
                    timeSlots, countPerSlot, skipWeekend);
            ra.addFlashAttribute("msg", count > 0
                    ? "放号成功，共生成 " + count + " 个号源"
                    : "这些时段已有号源，本次未新增（已自动跳过重复号源）");
        } catch (DateTimeParseException e) {
            ra.addFlashAttribute("msg", "放号失败：日期格式不正确，请选择有效日期");
        } catch (IllegalArgumentException e) {
            ra.addFlashAttribute("msg", "放号失败：" + e.getMessage());
        }
        // PRG：放号后重定向，避免用户刷新页面重复放号
        return "redirect:/admin/schedules";
    }

    @PostMapping("/admin/schedule/del/{id}")
    public String delSchedule(@PathVariable Long id, RedirectAttributes ra) {
        try {
            adminService.deleteSchedule(id);
            ra.addFlashAttribute("msg", "号源已删除");
        } catch (BizException e) {
            ra.addFlashAttribute("msg", "删除失败：" + e.getMessage());
        }
        return "redirect:/admin/schedules";
    }

    // ===== 公告管理 =====

    @GetMapping("/admin/announcements")
    public String announcements(Model model, HttpSession session) {
        common(model, session);
        model.addAttribute("announcements", adminService.listAnnouncements());
        return "admin/announcements";
    }

    @PostMapping("/admin/announcement/save")
    public String saveAnnouncement(String title, String content) {
        adminService.saveAnnouncement(title, content);
        return "redirect:/admin/announcements";
    }

    @PostMapping("/admin/announcement/del/{id}")
    public String delAnnouncement(@PathVariable Long id) {
        adminService.deleteAnnouncement(id);
        return "redirect:/admin/announcements";
    }

    // ===== 患者管理 =====

    @GetMapping("/admin/patients")
    public String patients(Model model, HttpSession session) {
        common(model, session);
        model.addAttribute("patients", adminService.listPatients());
        return "admin/patients";
    }

    @PostMapping("/admin/patient/toggle/{id}")
    public String togglePatient(@PathVariable Long id) {
        adminService.togglePatientStatus(id);
        return "redirect:/admin/patients";
    }

    // ===== 订单管理 =====

    @GetMapping("/admin/orders")
    public String orders(@RequestParam(required = false) String status,
                         Model model, HttpSession session) {
        common(model, session);
        model.addAttribute("orders", adminService.listOrders(status));
        model.addAttribute("statusFilter", status == null ? "" : status);
        return "admin/orders";
    }

    @PostMapping("/admin/order/refund/{id}")
    public String refundOrder(@PathVariable Long id, RedirectAttributes ra) {
        try {
            adminService.adminRefund(id);
            ra.addFlashAttribute("msg", "退单成功，已退款并释放号源，患者会收到取消通知");
        } catch (BizException e) {
            ra.addFlashAttribute("msg", "退单失败：" + e.getMessage());
        }
        return "redirect:/admin/orders";
    }

    // ===== 知识库管理（AI 助手数据源） =====

    @GetMapping("/admin/knowledge")
    public String knowledge(Model model, HttpSession session) {
        common(model, session);
        model.addAttribute("items", adminService.listKnowledge());
        return "admin/knowledge";
    }

    @PostMapping("/admin/knowledge/save")
    public String saveKnowledge(Long id, String keywords, String answer, String category) {
        adminService.saveKnowledge(id, keywords, answer, category);
        return "redirect:/admin/knowledge";
    }

    @PostMapping("/admin/knowledge/del/{id}")
    public String delKnowledge(@PathVariable Long id) {
        adminService.deleteKnowledge(id);
        return "redirect:/admin/knowledge";
    }

    // ===== 系统设置 =====

    @GetMapping("/admin/settings")
    public String settings(Model model, HttpSession session) {
        common(model, session);
        model.addAttribute("settingList", adminSettingService.listAll());
        return "admin/settings";
    }

    @PostMapping("/admin/settings")
    public String saveSettings(javax.servlet.http.HttpServletRequest request) {
        java.util.Map<String, String> values = new java.util.HashMap<>();
        for (com.hospital.setting.Setting s : adminSettingService.listAll()) {
            String v = request.getParameter(s.getSettingKey());
            if (v != null) {
                values.put(s.getSettingKey(), v);
            }
        }
        adminSettingService.saveAll(values);
        return "redirect:/admin/settings";
    }

    // ===== 管理员个人中心 =====

    @GetMapping("/admin/profile")
    public String profile(Model model, HttpSession session) {
        common(model, session);
        return "admin/profile";
    }

    @PostMapping("/admin/password")
    public String changePassword(@RequestParam String oldPwd,
                                 @RequestParam String newPwd, HttpSession session) {
        User admin = (User) session.getAttribute("loginUser");
        User dbUser = adminUserMapper.selectById(admin.getId());
        if (dbUser == null || !dbUser.getPassword().equals(
                com.hospital.common.PasswordUtil.sha256(oldPwd))) {
            throw new BizException("原密码错误");
        }
        if (newPwd == null || newPwd.length() < 6) {
            throw new BizException("新密码至少 6 位");
        }
        dbUser.setPassword(com.hospital.common.PasswordUtil.sha256(newPwd));
        adminUserMapper.updateById(dbUser);
        return "redirect:/logout";
    }
}
