module quantel_physics
  use iso_c_binding
  implicit none

  integer, parameter :: FP = c_float
  real(FP), parameter :: PI = 3.14159265358979323846_FP
  real(FP), parameter :: WAVE_SPEED = 0.3_FP
  real(FP), parameter :: DAMPING = 0.98_FP
  real(FP), parameter :: DISPERSION_R = 1.00_FP
  real(FP), parameter :: DISPERSION_G = 0.97_FP
  real(FP), parameter :: DISPERSION_B = 0.94_FP

contains

  subroutine wave_step(wave, wave_prev, nx, ny, dt) bind(C, name="wave_step")
    integer(c_int), value, intent(in) :: nx, ny
    real(c_float), intent(in) :: dt
    real(c_float), intent(inout) :: wave(nx, ny, 3)
    real(c_float), intent(inout) :: wave_prev(nx, ny, 3)

    integer :: i, j, c
    real(FP) :: lap, vel, dispersion(3)
    real(FP), allocatable :: tmp(:,:,:)

    dispersion = [DISPERSION_R, DISPERSION_G, DISPERSION_B]

    allocate(tmp(nx, ny, 3))
    tmp = wave

    do c = 1, 3
      do j = 2, ny - 1
        do i = 2, nx - 1
          lap = wave(i+1, j, c) + wave(i-1, j, c) + &
                wave(i, j+1, c) + wave(i, j-1, c) - &
                4.0_FP * wave(i, j, c)

          vel = (wave(i, j, c) - wave_prev(i, j, c)) * DAMPING

          tmp(i, j, c) = wave(i, j, c) + vel + &
                         WAVE_SPEED * WAVE_SPEED * dt * dt * &
                         lap * dispersion(c)
        end do
      end do
    end do

    wave_prev = wave
    wave = tmp
    deallocate(tmp)

  end subroutine wave_step

  subroutine paint_brush(canvas, cx, cy, radius, r, g, b, nx, ny) bind(C, name="paint_brush")
    integer(c_int), value, intent(in) :: nx, ny
    real(c_float), value, intent(in) :: cx, cy, radius, r, g, b
    real(c_float), intent(inout) :: canvas(nx, ny, 3)

    integer :: i, j
    real(FP) :: dx, dy, dist, weight

    do j = 1, ny
      do i = 1, nx
        dx = real(i, FP) - cx
        dy = real(j, FP) - cy
        dist = sqrt(dx * dx + dy * dy)
        if (dist < radius) then
          weight = (1.0_FP - dist / radius) ** 2
          canvas(i, j, 1) = min(1.0_FP, canvas(i, j, 1) + r * weight * 0.3_FP)
          canvas(i, j, 2) = min(1.0_FP, canvas(i, j, 2) + g * weight * 0.3_FP)
          canvas(i, j, 3) = min(1.0_FP, canvas(i, j, 3) + b * weight * 0.3_FP)
        end if
      end do
    end do

  end subroutine paint_brush

  subroutine excite_wave(wave, wave_prev, cx, cy, radius, r, g, b, nx, ny) bind(C, name="excite_wave")
    integer(c_int), value, intent(in) :: nx, ny
    real(c_float), value, intent(in) :: cx, cy, radius, r, g, b
    real(c_float), intent(inout) :: wave(nx, ny, 3)
    real(c_float), intent(inout) :: wave_prev(nx, ny, 3)

    integer :: i, j
    real(FP) :: dx, dy, dist, weight

    do j = 1, ny
      do i = 1, nx
        dx = real(i, FP) - cx
        dy = real(j, FP) - cy
        dist = sqrt(dx * dx + dy * dy)
        if (dist < radius) then
          weight = (1.0_FP - dist / radius)
          wave(i, j, 1) = wave(i, j, 1) + r * weight * 0.05_FP
          wave(i, j, 2) = wave(i, j, 2) + g * weight * 0.05_FP
          wave(i, j, 3) = wave(i, j, 3) + b * weight * 0.05_FP
          wave_prev(i, j, 1) = wave_prev(i, j, 1) + r * weight * 0.05_FP
          wave_prev(i, j, 2) = wave_prev(i, j, 2) + g * weight * 0.05_FP
          wave_prev(i, j, 3) = wave_prev(i, j, 3) + b * weight * 0.05_FP
        end if
      end do
    end do

  end subroutine excite_wave

  subroutine subtractive_mix(canvas, paint_r, paint_g, paint_b, alpha, nx, ny) bind(C, name="subtractive_mix")
    integer(c_int), value, intent(in) :: nx, ny
    real(c_float), value, intent(in) :: paint_r, paint_g, paint_b, alpha
    real(c_float), intent(inout) :: canvas(nx, ny, 3)

    integer :: i, j
    real(FP) :: existing(3), pigment(3), mixed(3)

    pigment = [paint_r, paint_g, paint_b]

    do j = 1, ny
      do i = 1, nx
        existing = canvas(i, j, 1:3)
        mixed(1) = existing(1) * (1.0_FP - alpha) + existing(1) * pigment(1) * alpha
        mixed(2) = existing(2) * (1.0_FP - alpha) + existing(2) * pigment(2) * alpha
        mixed(3) = existing(3) * (1.0_FP - alpha) + existing(3) * pigment(3) * alpha
        canvas(i, j, 1:3) = min(mixed, 1.0_FP)
      end do
    end do

  end subroutine subtractive_mix

  subroutine temporal_decay(field, persistence, nx, ny) bind(C, name="temporal_decay")
    integer(c_int), value, intent(in) :: nx, ny
    real(c_float), value, intent(in) :: persistence
    real(c_float), intent(inout) :: field(nx, ny, 3)
    integer :: i, j, c

    do c = 1, 3
      do j = 1, ny
        do i = 1, nx
          field(i, j, c) = field(i, j, c) * persistence
        end do
      end do
    end do

  end subroutine temporal_decay

  subroutine composite_frame(canvas, wave, output, nx, ny) bind(C, name="composite_frame")
    integer(c_int), value, intent(in) :: nx, ny
    real(c_float), intent(in) :: canvas(nx, ny, 3)
    real(c_float), intent(in) :: wave(nx, ny, 3)
    real(c_float), intent(out) :: output(nx, ny, 3)

    integer :: i, j, c

    do j = 1, ny
      do i = 1, nx
        do c = 1, 3
          output(i, j, c) = min(1.0_FP, max(0.0_FP, &
            canvas(i, j, c) + wave(i, j, c)))
        end do
      end do
    end do

  end subroutine composite_frame

  subroutine chromatic_dispersion(wave, nx, ny, strength) bind(C, name="chromatic_dispersion")
    integer(c_int), value, intent(in) :: nx, ny
    real(c_float), value, intent(in) :: strength
    real(c_float), intent(inout) :: wave(nx, ny, 3)
    integer :: i, j
    real(FP) :: s, tmp

    s = strength

    do j = 2, ny - 1
      do i = 2, nx - 1
        tmp = wave(i, j, 1)
        wave(i, j, 1) = wave(i, j, 1) * (1.0_FP - s) + wave(i+1, j, 1) * s
        wave(i, j, 3) = wave(i, j, 3) * (1.0_FP - s) + wave(i-1, j, 3) * s
      end do
    end do

  end subroutine chromatic_dispersion

end module quantel_physics
