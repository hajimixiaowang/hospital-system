package com.hospital.user;

import com.hospital.common.BizException;
import org.springframework.stereotype.Controller;
import org.springframework.ui.Model;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;

import javax.servlet.http.HttpSession;

@Controller
public class AuthController {

    private final UserService userService;

    public AuthController(UserService userService) {
        this.userService = userService;
    }

    @GetMapping("/")
    public String index() {
        return "redirect:/login";
    }

    @GetMapping("/login")
    public String loginPage() {
        return "login";
    }

    @PostMapping("/login")
    public String doLogin(String username, String password, HttpSession session) {
        if (username == null || username.trim().isEmpty()
                || password == null || password.isEmpty()) {
            throw new BizException("用户名和密码不能为空");
        }
        User user = userService.login(username, password);
        session.setAttribute("loginUser", user);
        if (User.ROLE_DOCTOR.equals(user.getRole())) {
            return "redirect:/doctor";
        }
        if (User.ROLE_ADMIN.equals(user.getRole())) {
            return "redirect:/admin";
        }
        return "redirect:/patient";
    }

    @GetMapping("/register")
    public String registerPage() {
        return "register";
    }

    @PostMapping("/register")
    public String doRegister(String username, String password, String realName,
                             String phone, String patientType, Model model) {
        if (username == null || username.trim().isEmpty()
                || password == null || password.trim().isEmpty()) {
            throw new BizException("用户名和密码不能为空");
        }
        if (password.trim().length() < 6) {
            throw new BizException("密码至少 6 位");
        }
        if (realName == null || realName.trim().isEmpty()) {
            throw new BizException("真实姓名不能为空");
        }
        userService.register(username.trim(), password, realName.trim(), phone, patientType);
        model.addAttribute("msg", "注册成功，请登录");
        return "login";
    }

    @GetMapping("/logout")
    public String logout(HttpSession session) {
        session.invalidate();
        return "redirect:/login";
    }

    /** 角色越权统一跳这里，给出可读的提示（sendError 会丢掉自定义文案） */
    @GetMapping("/403")
    public String forbidden(Model model) {
        model.addAttribute("msg", "无权限访问该页面，请使用对应角色的账号登录");
        return "error";
    }
}
