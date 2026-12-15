%global debug_package %{nil}
%global __provides_exclude_from ^%{_libdir}/elan-0c6e-pressmatch/.*$

Name:           elan-0c6e-pressmatch
Version:        4.1
Release:        2%{?dist}
Summary:        Isolated ELAN 04f3:0c6e PressMatch libfprint backend for fprintd
License:        LGPL-2.1-or-later AND NIST-PD
URL:            https://github.com/mre31/elan-04f3-0c6e-libfprint

Source0:        libfprint-2.so.2
Source1:        COPYING
Source2:        60-elan-0c6e-pressmatch.conf

Requires:       fprintd
Requires:       libfprint%{?_isa} >= 1.94.100
ExclusiveArch:  x86_64

%description
Isolated libfprint build with the PressMatch 4.1-2 press-mode driver for
ELAN 04f3:0c6e (150x52) fingerprint sensors, loaded only by fprintd via a
systemd drop-in. Does not overwrite system libfprint files, PAM configs, or
existing fingerprint enrollments.

4.1-2 enhancements: 24-image mosaic enrollment without premature stop,
dynamic touch-settle frame selection, <30% partial-touch centering prompt,
verified background capture, enrollment coordinate-frame fix, and live-only
capture (boot pre-capture and file telemetry removed).

%install
install -Dpm 0755 %{SOURCE0} %{buildroot}%{_libdir}/elan-0c6e-pressmatch/libfprint-2.so.2
install -Dpm 0644 %{SOURCE1} %{buildroot}%{_licensedir}/%{name}/COPYING
install -Dpm 0644 %{SOURCE2} %{buildroot}%{_unitdir}/fprintd.service.d/60-elan-0c6e-pressmatch.conf

%post
if command -v restorecon >/dev/null 2>&1; then
    restorecon -RF %{_libdir}/elan-0c6e-pressmatch %{_unitdir}/fprintd.service.d/60-elan-0c6e-pressmatch.conf || :
fi
systemctl daemon-reload >/dev/null 2>&1 || :
systemctl try-restart fprintd.service >/dev/null 2>&1 || :

%postun
systemctl daemon-reload >/dev/null 2>&1 || :
systemctl try-restart fprintd.service >/dev/null 2>&1 || :

%files
%{_libdir}/elan-0c6e-pressmatch/
%license %{_licensedir}/%{name}/COPYING
%{_unitdir}/fprintd.service.d/60-elan-0c6e-pressmatch.conf

%changelog
* Mon Dec 14 2026 mre31 <noreply@github.com> - 4.1-2
- 24-image mosaic enrollment, dynamic settle frame selection, <30% partial-touch prompt, verified background capture, coordinate-frame fix, live-only capture

