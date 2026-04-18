program hello_quantel
  use iso_c_binding
  use quantel_physics
  implicit none

  integer, parameter :: NX = 512
  integer, parameter :: NY = 512
  integer, parameter :: NSTEPS = 600
  real(c_float), allocatable :: canvas(:,:,:), wave(:,:,:), wave_prev(:,:,:), output(:,:,:)
  real(c_float) :: dt, t
  integer :: step

  allocate(canvas(NX, NY, 3))
  allocate(wave(NX, NY, 3))
  allocate(wave_prev(NX, NY, 3))
  allocate(output(NX, NY, 3))

  canvas = 0.0_c_float
  wave = 0.0_c_float
  wave_prev = 0.0_c_float
  output = 0.0_c_float
  dt = 1.0_c_float

  write(*, '(A)') '=========================================='
  write(*, '(A)') '  QUANTEL PAINTBOX - Physics Hello World'
  write(*, '(A)') '  Ada Assurance + Fortran GPU Physics'
  write(*, '(A)') '=========================================='
  write(*, '(A,I0,A,I0)') '  Canvas: ', NX, 'x', NY
  write(*, '(A,I0)') '  Steps:  ', NSTEPS
  write(*, '(A)') '  Layers: paint (persistent) + wave (transient)'
  write(*, '(A)') ''

  call paint_brush(canvas, &
    real(NX/2, c_float), real(NY/2, c_float), 60.0_c_float, &
    0.1_c_float, 0.0_c_float, 0.15_c_float, NX, NY)

  do step = 1, NSTEPS
    t = real(step, c_float) * dt

    if (mod(step, 40) == 1) then
      call paint_brush(canvas, &
        real(NX/2, c_float) + 100.0_c_float * sin(t * 0.02_c_float), &
        real(NY/2, c_float) + 100.0_c_float * cos(t * 0.03_c_float), &
        25.0_c_float, &
        0.9_c_float + 0.1_c_float * sin(t * 0.01_c_float), &
        0.3_c_float + 0.2_c_float * sin(t * 0.02_c_float + 2.094_c_float), &
        0.2_c_float + 0.3_c_float * sin(t * 0.03_c_float + 4.189_c_float), &
        NX, NY)
      call excite_wave(wave, wave_prev, &
        real(NX/2, c_float) + 100.0_c_float * sin(t * 0.02_c_float), &
        real(NY/2, c_float) + 100.0_c_float * cos(t * 0.03_c_float), &
        40.0_c_float, &
        1.0_c_float, 0.5_c_float, 0.2_c_float, &
        NX, NY)
    end if

    if (mod(step, 70) == 35) then
      call paint_brush(canvas, &
        real(NX/2, c_float) + 150.0_c_float * cos(t * 0.015_c_float), &
        real(NY/2, c_float) + 150.0_c_float * sin(t * 0.02_c_float), &
        18.0_c_float, &
        0.2_c_float, 0.8_c_float, 0.9_c_float, &
        NX, NY)
      call excite_wave(wave, wave_prev, &
        real(NX/2, c_float) + 150.0_c_float * cos(t * 0.015_c_float), &
        real(NY/2, c_float) + 150.0_c_float * sin(t * 0.02_c_float), &
        35.0_c_float, &
        0.3_c_float, 0.7_c_float, 1.0_c_float, &
        NX, NY)
    end if

    call wave_step(wave, wave_prev, NX, NY, dt)

    call temporal_decay(wave, 0.995_c_float, NX, NY)

    if (mod(step, 8) == 0) then
      call chromatic_dispersion(wave, NX, NY, 0.03_c_float)
    end if

    if (mod(step, 30) == 0) then
      call composite_frame(canvas, wave, output, NX, NY)
      write(*, '(A,I4,A,F6.3,A,F8.5)') &
        '  Step ', step, ' | max_wave=', &
        maxval(abs(wave)), ' | paint_energy=', sum(canvas*canvas) / (NX*NY*3)
    end if
  end do

  call composite_frame(canvas, wave, output, NX, NY)
  call write_ppm('quantel_output.ppm', output, NX, NY)

  write(*, '(A)') ''
  write(*, '(A)') '  Output written to quantel_output.ppm'
  write(*, '(A)') '  Hello, Quantel Physics World!'

  deallocate(canvas, wave, wave_prev, output)

contains

  subroutine write_ppm(filename, data, w, h)
    character(len=*), intent(in) :: filename
    integer, intent(in) :: w, h
    real(c_float), intent(in) :: data(w, h, 3)
    integer :: iu, i, j
    integer :: r, g, b

    open(newunit=iu, file=filename, status='replace', action='write')
    write(iu, '(A)') 'P3'
    write(iu, '(I0,A,I0,A)') w, ' ', h, ' 255'

    do j = 1, h
      do i = 1, w
        r = min(255, max(0, int(data(i, j, 1) * 255.0_c_float)))
        g = min(255, max(0, int(data(i, j, 2) * 255.0_c_float)))
        b = min(255, max(0, int(data(i, j, 3) * 255.0_c_float)))
        write(iu, '(I0,A,I0,A,I0)', advance='no') r, ' ', g, ' ', b
        if (i < w) write(iu, '(A)', advance='no') ' '
      end do
      write(iu, '(A)') ''
    end do
    close(iu)
  end subroutine write_ppm

end program hello_quantel
