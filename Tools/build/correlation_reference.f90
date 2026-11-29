! Independent high-precision reference for finite, nonconstant Pearson data.
program correlation_reference
    use, intrinsic :: iso_fortran_env, only: real64, input_unit, output_unit, iostat_end
    use, intrinsic :: ieee_arithmetic, only: ieee_is_finite
    implicit none
    integer, parameter :: wide = selected_real_kind(33, 4931)
    integer, parameter :: max_points = 4096
    real(wide) :: x(max_points), y(max_points), sx, sy, sxy
    real(real64) :: a, b
    integer :: n, i, status

    do
        read(input_unit, *, iostat=status) n
        if (status == iostat_end) exit
        if (status /= 0) stop 1
        if (n < 2 .or. n > max_points) stop 2
        do i = 1, n
            read(input_unit, *, iostat=status) a, b
            if (status /= 0) stop 3
            if (.not. ieee_is_finite(a) .or. .not. ieee_is_finite(b)) stop 4
            x(i) = real(a, wide)
            y(i) = real(b, wide)
        end do
        x(:n) = x(:n) - sum(x(:n)) / real(n, wide)
        y(:n) = y(:n) - sum(y(:n)) / real(n, wide)
        sx = sum(x(:n)**2)
        sy = sum(y(:n)**2)
        if (sx <= 0.0_wide .or. sy <= 0.0_wide) stop 5
        sxy = sum(x(:n) * y(:n))
        write(output_unit, '(ES45.35E4)', iostat=status) sxy / (sqrt(sx) * sqrt(sy))
        if (status /= 0) stop 6
    end do
end program correlation_reference
